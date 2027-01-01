-- Mrglgram: Holidays
-- Dresses your murloc up while one of the game's holidays is on.

local _, ns = ...

-- "word" is looked for in the name of each holiday on the in-game calendar.
-- "from" and "to" are month and day, for holidays with the same dates every year.
-- They are used if the calendar doesn't list the holiday.
local HOLIDAYS = {
    { id = "winter", name = "Winter Veil", word = "winter veil", from = 1215, to = 102 },
    { id = "hallow", name = "Hallow's End", word = "hallow", from = 1018, to = 1101 },
    { id = "fire", name = "Midsummer", word = "midsummer", from = 621, to = 705 },
    { id = "noble", name = "Noblegarden", word = "noblegarden" },
    { id = "love", name = "Love is in the Air", word = "love is in the air" },
    { id = "brew", name = "Brewfest", word = "brewfest" },
    { id = "lunar", name = "the Lunar Festival", word = "lunar festival" },
}

local current -- today's holiday, if there is one

function ns.Holiday()
    return ns.db.outfits and current or nil
end

-- What your murloc is wearing now: a holiday outfit, or the hat you chose.
function ns.MurlocHat()
    local holiday = ns.Holiday()
    return holiday and holiday.id or ns.db.murloc.hat
end

-- True for anything a murloc can wear. Used to check what other players send.
function ns.CanWear(id)
    for _, holiday in ipairs(HOLIDAYS) do
        if holiday.id == id then return true end
    end
    return ns.IsHat(id)
end

local function FromCalendar()
    local today, shown = C_DateAndTime.GetCurrentCalendarTime(), C_Calendar.GetMonthInfo(0)
    if not today or not shown then return nil end
    -- The calendar counts months from the one it is showing.
    local offset = (today.year - shown.year) * 12 + today.month - shown.month
    for i = 1, C_Calendar.GetNumDayEvents(offset, today.monthDay) or 0 do
        local event = C_Calendar.GetDayEvent(offset, today.monthDay, i)
        if event and not ns.IsSecret(event.title, event.calendarType)
            and event.calendarType == "HOLIDAY" and type(event.title) == "string" then
            local title = event.title:lower()
            for _, holiday in ipairs(HOLIDAYS) do
                if title:find(holiday.word, 1, true) then return holiday end
            end
        end
    end
end

local function FromDate()
    local today = tonumber(date("%m%d"))
    for _, holiday in ipairs(HOLIDAYS) do
        local from, to = holiday.from, holiday.to
        if from and from <= to and today >= from and today <= to then return holiday end
        if from and from > to and (today >= from or today <= to) then return holiday end -- over New Year
    end
end

function ns.CheckHoliday()
    if not ns.db then return end -- still loading
    local ok, holiday = pcall(FromCalendar)
    holiday = ok and holiday or FromDate()
    if holiday == current then return end
    current = holiday
    ns.MurlocChanged()
    ns.DrawMurloc()
    ns.Refresh()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST")
frame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent(event)
        pcall(C_Calendar.OpenCalendar) -- asks the game to load the calendar, without showing it
        C_Timer.NewTicker(600, ns.CheckHoliday)
    end
    ns.CheckHoliday()
end)
