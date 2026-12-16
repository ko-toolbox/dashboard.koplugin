-- news.lua -- what the "News" card says about KOReader's News downloader.
--
-- The News downloader saves one file per article, in one folder per feed,
-- under its download folder. The card shows how many articles the last sync
-- brought and when; a sync writes its files within a few minutes, so the
-- last sync is every article written less than BATCH_GAP before the newest.
--
-- Kept out of main.lua so it can be exercised without KOReader: the folder
-- walk takes an injectable `lfs`.

local News = {}

-- Files written this long before the newest one still belong to its sync.
-- A sync of ~30 articles took under 2 minutes on a Kobo Aura (2026-12-16).
News.BATCH_GAP = 30 * 60

-- The extensions the News downloader writes (EPUB, or the page itself when
-- a feed links to a document KOReader opens directly).
local ARTICLE_EXT = { epub = true, html = true, htm = true, pdf = true }

-- The download folder: the one chosen in the News downloader's settings,
-- else <data dir>/news/. Always ends with "/".
--   custom: news_settings.lua's "custom_dl_dir", or nil
function News.folder(custom, data_dir)
    local dir = (type(custom) == "string" and custom ~= "") and custom or (data_dir .. "/news")
    if dir:sub(-1) ~= "/" then dir = dir .. "/" end
    return dir
end

-- Article files one folder down (feed folders), as { path, mtime }.
-- A missing folder gives an empty list.
function News.scan(dir, lfs)
    local out = {}
    if not lfs or lfs.attributes(dir, "mode") ~= "directory" then return out end
    for feed in lfs.dir(dir) do
        local feed_dir = dir .. feed
        if feed:sub(1, 1) ~= "." and lfs.attributes(feed_dir, "mode") == "directory" then
            for name in lfs.dir(feed_dir) do
                local ext = name:match("%.([^.]+)$")
                if name:sub(1, 1) ~= "." and ext and ARTICLE_EXT[ext:lower()] then
                    local path = feed_dir .. "/" .. name
                    local mtime = lfs.attributes(path, "modification")
                    if mtime then out[#out + 1] = { path = path, mtime = mtime } end
                end
            end
        end
    end
    return out
end

-- { count = articles of the last sync, ts = when it ended } or nil when
-- there is no article at all.
function News.lastSync(files)
    local newest
    for _i, f in ipairs(files) do
        if not newest or f.mtime > newest then newest = f.mtime end
    end
    if not newest then return nil end
    local count = 0
    for _i, f in ipairs(files) do
        if f.mtime >= newest - News.BATCH_GAP then count = count + 1 end
    end
    return { count = count, ts = newest }
end

return News
