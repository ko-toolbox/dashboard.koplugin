-- The News card: which folder it reads, which files count as articles, and
-- how many belong to the last sync.
local DIR = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])") or "./"
package.path = DIR .. "?.lua;" .. package.path

describe("News", function()
    local News
    setup(function() News = require("news") end)

    -- A fake lfs over a table: { ["/news/"] = { feed = { ["a.epub"] = mtime } } }.
    local function fakeLfs(tree)
        local nodes = {}
        local function add(path, node)
            nodes[path] = node
            if type(node) == "table" then
                for name, child in pairs(node) do add(path .. "/" .. name, child) end
            end
        end
        for root, node in pairs(tree) do add(root:gsub("/$", ""), node) end
        local function get(path) return nodes[(path:gsub("/$", ""))] end
        return {
            attributes = function(path, what)
                local node = get(path)
                if node == nil then return nil end
                if what == "mode" then return type(node) == "table" and "directory" or "file" end
                if what == "modification" then return type(node) == "number" and node or nil end
            end,
            dir = function(path)
                local names = {}
                for name in pairs(get(path) or {}) do names[#names + 1] = name end
                table.sort(names)
                local i = 0
                return function() i = i + 1; return names[i] end
            end,
        }
    end

    describe("folder", function()
        it("uses <data dir>/news/ when no folder was chosen", function()
            assert.are.equal("/mnt/onboard/.adds/koreader/news/", News.folder(nil, "/mnt/onboard/.adds/koreader"))
            assert.are.equal("/data/news/", News.folder("", "/data"))
        end)

        it("uses the chosen folder, always ending with a slash", function()
            assert.are.equal("/mnt/sd/news/", News.folder("/mnt/sd/news", "/data"))
            assert.are.equal("/mnt/sd/news/", News.folder("/mnt/sd/news/", "/data"))
        end)
    end)

    describe("scan", function()
        it("finds articles one folder down, by extension", function()
            local lfs = fakeLfs{ ["/news/"] = {
                ["franceinfo"] = { ["a.epub"] = 10, ["b.EPUB"] = 11, ["c.html"] = 12, ["notes.txt"] = 13 },
                ["RFI"] = { ["d.pdf"] = 14 },
                ["feed_config.lua"] = 1,
            } }
            local files = News.scan("/news/", lfs)
            local names = {}
            for i, f in ipairs(files) do names[i] = f.path:match("[^/]+$") end
            table.sort(names)
            assert.are.same({ "a.epub", "b.EPUB", "c.html", "d.pdf" }, names)
        end)

        it("skips hidden files and folders (macOS leaves ._ files on the reader)", function()
            local lfs = fakeLfs{ ["/news/"] = {
                ["feed"] = { ["._a.epub"] = 10, ["a.epub"] = 10 },
                [".hidden"] = { ["b.epub"] = 10 },
            } }
            assert.are.equal(1, #News.scan("/news/", lfs))
        end)

        it("gives nothing for a missing folder", function()
            assert.are.same({}, News.scan("/nowhere/", fakeLfs{}))
            assert.are.same({}, News.scan("/news/", nil))
        end)
    end)

    describe("lastSync", function()
        it("is nil without any article", function()
            assert.is_nil(News.lastSync({}))
        end)

        it("counts the articles of the last sync only", function()
            local day = 86400
            local files = {
                { mtime = 1000 }, { mtime = 1100 },                    -- yesterday's sync
                { mtime = day }, { mtime = day + 60 }, { mtime = day + 98 }, -- today's
            }
            assert.are.same({ count = 3, ts = day + 98 }, News.lastSync(files))
        end)

        it("keeps a slow sync together, up to BATCH_GAP before the newest file", function()
            local t = 100000
            local files = { { mtime = t }, { mtime = t - News.BATCH_GAP }, { mtime = t - News.BATCH_GAP - 1 } }
            assert.are.equal(2, News.lastSync(files).count)
        end)
    end)
end)
