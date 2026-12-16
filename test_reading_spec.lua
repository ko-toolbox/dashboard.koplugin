-- The Reading card: days, week total, streak and bar heights.
local DIR = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])") or "./"
package.path = DIR .. "?.lua;" .. package.path

describe("Reading", function()
    local Reading
    setup(function() Reading = require("reading") end)

    -- Wednesday 2026-12-16, 08:30 local time.
    local NOW = os.time{ year = 2026, month = 12, day = 16, hour = 8, min = 30, sec = 0 }

    it("names the days back from today, across a month end", function()
        assert.are.equal("2026-12-16", Reading.dayKey(NOW, 0))
        assert.are.equal("2026-12-15", Reading.dayKey(NOW, 1))
        assert.are.equal("2026-11-30", Reading.dayKey(NOW, 16))
        assert.are.equal(3, Reading.weekday(NOW, 0))  -- Wednesday
        assert.are.equal(0, Reading.weekday(NOW, 3))  -- Sunday
    end)

    it("keeps whole days across a daylight saving change", function()
        -- 2026-03-29 is 23 hours long in Europe; noon arithmetic must not skip a day.
        local after = os.time{ year = 2026, month = 3, day = 30, hour = 0, min = 30, sec = 0 }
        assert.are.equal("2026-03-29", Reading.dayKey(after, 1))
        assert.are.equal("2026-03-28", Reading.dayKey(after, 2))
    end)

    it("sums the last 7 days, today last, and leaves out older days", function()
        local r = Reading.summary({
            ["2026-12-16"] = 600, ["2026-12-14"] = 1800, ["2026-12-10"] = 300,
            ["2026-12-09"] = 9999, -- 7 days ago: outside the week
        }, NOW)
        assert.are.equal(7, #r.days)
        assert.are.equal(600, r.today)
        assert.are.equal(2700, r.week)
        assert.are.equal(600, r.days[7].secs)
        assert.are.equal(300, r.days[1].secs)
        assert.are.equal(3, r.days[7].weekday)
    end)

    it("is nil without reading this week", function()
        assert.is_nil(Reading.summary({}, NOW))
        assert.is_nil(Reading.summary({ ["2026-12-16"] = 30 }, NOW))
        assert.is_nil(Reading.summary(nil, NOW))
    end)

    it("counts the streak up to today, or up to yesterday while today is empty", function()
        local per_day = { ["2026-12-16"] = 120, ["2026-12-15"] = 600, ["2026-12-14"] = 61,
                          ["2026-12-13"] = 30, ["2026-12-12"] = 900 }
        assert.are.equal(3, Reading.summary(per_day, NOW).streak)
        per_day["2026-12-16"] = nil
        assert.are.equal(2, Reading.summary(per_day, NOW).streak)
        per_day["2026-12-15"] = nil
        assert.are.equal(0, Reading.summary(per_day, NOW).streak)
    end)

    it("follows a streak beyond the 7 days shown", function()
        local per_day = {}
        for k = 0, 19 do per_day[Reading.dayKey(NOW, k)] = 600 end
        assert.are.equal(20, Reading.summary(per_day, NOW).streak)
    end)

    it("scales bars to the busiest day, with a visible minimum", function()
        local days = { { secs = 0 }, { secs = 3600 }, { secs = 1800 }, { secs = 10 } }
        assert.are.same({ 0, 40, 20, 3 }, Reading.barHeights(days, 40, 3))
        assert.are.same({ 0, 0 }, Reading.barHeights({ { secs = 0 }, { secs = 0 } }, 40, 3))
    end)

    it("asks the database for local days since a given time", function()
        local sql = Reading.sql(1765843200.7)
        assert.truthy(sql:find("date(start_time, 'unixepoch', 'localtime')", 1, true))
        assert.truthy(sql:find(">= 1765843200 GROUP", 1, true))
        assert.truthy(sql:find("GROUP BY d", 1, true))
    end)
end)
