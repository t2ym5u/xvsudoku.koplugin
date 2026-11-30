local DIR = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])") or "./"

package.preload["gettext"] = function()
    return setmetatable({}, { __call = function(_, s) return s end })
end
package.path = DIR .. "common/?.lua;" .. DIR .. "?.lua;" .. package.path

describe("XV sudoku", function()
    local Mod, Board, LS

    setup(function()
        Mod = assert(loadfile(DIR .. "board.lua"))()
        Board = Mod.XVBoard
        LS = require("logic_solver")
    end)

    local function newBoard(level, seed)
        math.randomseed(seed)
        local b = Board:new()
        b:generate(level, math.random)
        return b
    end

    it("every pair adding up to 10 has its X, to 5 its V, and no other pair a mark", function()
        local b = newBoard("medium", 1)
        for r = 1, 9 do
            for c = 1, 9 do
                for _, dir in ipairs({ "right", "down" }) do
                    local r2, c2 = r + (dir == "down" and 1 or 0), c + (dir == "right" and 1 or 0)
                    if r2 <= 9 and c2 <= 9 then
                        local sum = b.solution[r][c] + b.solution[r2][c2]
                        local want = sum == 10 and "x" or sum == 5 and "v" or nil
                        assert.are.equal(want, b:getDot(r, c, dir))
                    else
                        assert.is_nil(b:getDot(r, c, dir))
                    end
                end
            end
        end
    end)

    it("gives the solver one relation per side-by-side pair", function()
        local b = newBoard("easy", 2)
        local cons = b:getConstraints()
        assert.are.equal(144, #cons.pairs)
        for _, p in ipairs(cons.pairs) do
            assert.is_truthy(({ x = true, v = true, xv_none = true })[p.rel])
        end
    end)

    it("the puzzle needs the marks: deducible with them, not without", function()
        for seed = 1, 4 do
            local b = newBoard("hard", seed)
            assert.is_true(LS.solve(b.puzzle, 9, 3, 3, nil, { cons = b:getConstraints() }).solved)
            assert.is_false(LS.solve(b.puzzle, 9, 3, 3, nil, {}).solved)
        end
    end)

    it("hints reason with the marks and fill the whole grid", function()
        local b = newBoard("hard", 2)
        local guard = 0
        while guard < 81 do
            local step = LS.nextPlacement(b:getWorkingGrid(), 9, 3, 3, nil, { cons = b:getConstraints() })
            if not step then break end
            local p = step.placements[1]
            assert.are.equal(b.solution[p.r][p.c], p.digit)
            b.user[p.r][p.c] = p.digit
            guard = guard + 1
        end
        assert.are.equal(0, b:getRemainingCells())
    end)

    it("flags a pair that breaks its mark, or adds up to 10 without one", function()
        local b = newBoard("easy", 3)
        local done_mark, done_none = false, false
        for r = 1, 9 do
            for c = 1, 8 do
                if b.puzzle[r][c] == 0 and b.puzzle[r][c + 1] == 0 then
                    local mark = b:getDot(r, c, "right")
                    if mark == "x" and not done_mark then
                        b.user[r][c], b.user[r][c + 1] = 2, 4      -- 6, not 10
                        done_mark = true
                    elseif not mark and not done_none then
                        b.user[r][c], b.user[r][c + 1] = 3, 7      -- 10, unmarked
                        done_none = true
                    end
                    if b.user[r][c] ~= 0 then
                        b:recalcConflicts()
                        assert.is_true(b:isConflict(r, c))
                        assert.is_true(b:isConflict(r, c + 1))
                        b.user[r][c], b.user[r][c + 1] = 0, 0
                    end
                end
            end
        end
        assert.is_true(done_none)
    end)

    it("round-trips the marks; refuses a save without them", function()
        local b = newBoard("easy", 4)
        local b2 = Board:new()
        assert.is_true(b2:load(b:serialize()))
        assert.are.equal(b.dots, b2.dots)
        local data = b:serialize()
        data.dots = "w"
        assert.is_false(Board:new():load(data))
    end)
end)
