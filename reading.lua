-- The Reading card's numbers: time read on each of the last days, the week's
-- total and the streak of days with some reading, from the Reading
-- statistics plugin's database (statistics.sqlite3, table page_stat_data:
-- one row per page view, with its start_time and duration in seconds).
--
-- Kept out of main.lua so it can be exercised without KOReader: the day
-- boundaries (local midnight, daylight saving changes) are where an
-- off-by-one hides.

local Reading = {}

-- Days shown on the card, today last.
Reading.DAYS = 7
-- A day counts as a reading day from this many seconds.
Reading.MIN_DAY = 60
-- How far back the streak is looked for.
Reading.STREAK_DAYS = 400

-- The "YYYY-MM-DD" (local time) of the day `k` days before the one `now`
-- falls in. Noon of that day is used, so a daylight saving change (23 or
-- 25 hour days) never moves it to the next or previous day.
function Reading.dayKey(now, k)
    local t = os.date("*t", now)
    t.hour, t.min, t.sec = 12, 0, 0
    t.day = t.day - (k or 0)
    return os.date("%Y-%m-%d", os.time(t))
end

-- Its weekday, 0 = Sunday, as os.date("%w").
function Reading.weekday(now, k)
    local t = os.date("*t", now)
    t.hour, t.min, t.sec = 12, 0, 0
    t.day = t.day - (k or 0)
    return tonumber(os.date("%w", os.time(t)))
end

-- The SQL giving seconds read per local day since `since` (a timestamp):
-- rows of (day "YYYY-MM-DD", seconds).
function Reading.sql(since)
    return string.format(
        "SELECT date(start_time, 'unixepoch', 'localtime') AS d, sum(duration) "
        .. "FROM page_stat_data WHERE start_time >= %d GROUP BY d;", math.floor(since))
end

-- What the card shows, from `per_day` ({ ["YYYY-MM-DD"] = seconds }):
--   days   = { {secs =, weekday =}, ... }  Reading.DAYS of them, today last
--   today  = seconds read today
--   week   = seconds read over those days
--   streak = days in a row with reading, up to today (or yesterday, while
--            today has none yet); 0 when there is none
-- nil when nothing was read over those days: the card is then left out.
function Reading.summary(per_day, now)
    per_day = per_day or {}
    local days, week = {}, 0
    for k = Reading.DAYS - 1, 0, -1 do
        local secs = tonumber(per_day[Reading.dayKey(now, k)]) or 0
        days[#days + 1] = { secs = secs, weekday = Reading.weekday(now, k) }
        week = week + secs
    end
    if week < Reading.MIN_DAY then return nil end
    local streak, k = 0, 0
    if (tonumber(per_day[Reading.dayKey(now, 0)]) or 0) < Reading.MIN_DAY then k = 1 end
    while k < Reading.STREAK_DAYS and (tonumber(per_day[Reading.dayKey(now, k)]) or 0) >= Reading.MIN_DAY do
        streak = streak + 1
        k = k + 1
    end
    return { days = days, today = days[#days].secs, week = week, streak = streak }
end

-- Bar heights for `days`, scaled to the busiest day: `max_h` pixels for it,
-- 0 for a day without reading, at least `min_h` for a day with some.
function Reading.barHeights(days, max_h, min_h)
    local top = 0
    for _i, d in ipairs(days) do top = math.max(top, d.secs) end
    local out = {}
    for i, d in ipairs(days) do
        if d.secs <= 0 or top <= 0 then
            out[i] = 0
        else
            out[i] = math.max(min_h or 1, math.floor(max_h * d.secs / top + 0.5))
        end
    end
    return out
end

return Reading
