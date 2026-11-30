local _dir = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])") or "./"
local function lrequire_common(name)
    local key = _dir .. "common/" .. name
    if not package.loaded[key] then
        package.loaded[key] = assert(loadfile(_dir .. "common/" .. name .. ".lua"))()
    end
    return package.loaded[key]
end

local grid_utils       = lrequire_common("sudoku_grid_utils")
local puzzle_generator = lrequire_common("puzzle_generator")
local BaseBoard        = lrequire_common("base_board")

local emptyGrid        = grid_utils.emptyGrid
local emptyNotes       = grid_utils.emptyNotes
local emptyMarkerGrid  = grid_utils.emptyMarkerGrid
local copyGrid         = grid_utils.copyGrid
local copyNotes        = grid_utils.copyNotes

local generateSolvedBoard = puzzle_generator.generateSolvedBoard
local createPuzzle        = puzzle_generator.createPuzzle

local DEFAULT_DIFFICULTY = "medium"
local N = 9

-- XV sudoku: classic 9x9 rules, and letters between side-by-side cells: an
-- X joins two digits that add up to 10, a V two that add up to 5. Every
-- pair that qualifies has its letter, so where there is none the two
-- digits add up to neither (the classic XV rule). The marks are read off
-- the solution and given to the generator as cell constraints (relations
-- "x", "v" and "xv_none" of logic_solver.lua), so it digs out the clues
-- they make unnecessary.

-- Three levels, dug as sudoku-common's Easy, Hard and Expert, as Dot
-- Sudoku does: with every mark telling something, a Medium dug as such
-- comes out about as deep as Hard (18.3 against 16.6 clues on average, 8
-- seeds, 2026-11-30). So about 37, 17 and 3 clues; worst generation 0.15 s
-- under LuaJIT on the Mac.
local LEVELS    = { "easy", "medium", "hard" }
local GEN_LEVEL = { easy = "easy", medium = "hard", hard = "expert", expert = "expert" }

-- Marks as a string of 2 * 81 characters: for each cell, row by row, the
-- mark to its right then the mark below it: "x", "v" or "." (none).
local function emptyDots()
    return string.rep(".", 2 * N * N)
end

local function dotsFrom(solution)
    local out = {}
    for r = 1, N do
        for c = 1, N do
            for k, d in ipairs({ { 0, 1 }, { 1, 0 } }) do
                local r2, c2 = r + d[1], c + d[2]
                local ch = "."
                if r2 <= N and c2 <= N then
                    local sum = solution[r][c] + solution[r2][c2]
                    if sum == 10 then ch = "x" elseif sum == 5 then ch = "v" end
                end
                out[((r - 1) * N + c - 1) * 2 + k] = ch
            end
        end
    end
    return table.concat(out)
end

local function validDots(s)
    return type(s) == "string" and #s == 2 * N * N and not s:find("[^xv%.]")
end

local XVBoard = setmetatable({}, { __index = BaseBoard })
XVBoard.__index = XVBoard

function XVBoard:new()
    local board = {
        n               = N,
        box_rows        = 3,
        box_cols        = 3,
        grid_id         = "9x9",
        dots            = emptyDots(),
        puzzle          = emptyGrid(N),
        solution        = emptyGrid(N),
        user            = emptyGrid(N),
        conflicts       = emptyGrid(N),
        notes           = emptyNotes(N),
        wrong_marks     = emptyMarkerGrid(N),
        selected        = { row = 1, col = 1 },
        difficulty      = DEFAULT_DIFFICULTY,
        reveal_solution = false,
        undo_stack      = {},
    }
    setmetatable(board, self)
    board:recalcConflicts()
    return board
end

-- The mark to the right of (row, col) (dir "right") or below it ("down"):
-- "x", "v" or nil.
function XVBoard:getDot(row, col, dir)
    local k = ((row - 1) * N + col - 1) * 2 + (dir == "down" and 2 or 1)
    local ch = self.dots:sub(k, k)
    if ch == "." then return nil end
    return ch
end

-- The marks as logic_solver cell constraints (cached per marks string):
-- every side-by-side pair gets one, "xv_none" where there is no mark.
function XVBoard:getConstraints()
    if self._cons_key ~= self.dots then
        local pairs_list = {}
        local REL = { x = "x", v = "v" }
        for r = 1, N do
            for c = 1, N do
                local a = (r - 1) * N + c
                if c < N then
                    pairs_list[#pairs_list + 1] = { a = a, b = a + 1, rel = REL[self:getDot(r, c, "right")] or "xv_none" }
                end
                if r < N then
                    pairs_list[#pairs_list + 1] = { a = a, b = a + N, rel = REL[self:getDot(r, c, "down")] or "xv_none" }
                end
            end
        end
        self._cons, self._cons_key = { pairs = pairs_list }, self.dots
    end
    return self._cons
end

-- Classic conflicts, plus two filled side-by-side cells whose sum breaks
-- their mark (or the lack of one).
function XVBoard:recalcConflicts()
    BaseBoard.recalcConflicts(self)
    for r = 1, N do
        for c = 1, N do
            local a = self:getWorkingValue(r, c)
            for _, dir in ipairs({ "right", "down" }) do
                local r2, c2 = r + (dir == "down" and 1 or 0), c + (dir == "right" and 1 or 0)
                if a ~= 0 and r2 <= N and c2 <= N then
                    local b = self:getWorkingValue(r2, c2)
                    if b ~= 0 then
                        local mark, sum = self:getDot(r, c, dir), a + b
                        local ok
                        if mark == "x" then ok = sum == 10
                        elseif mark == "v" then ok = sum == 5
                        else ok = sum ~= 10 and sum ~= 5 end
                        if not ok then
                            self.conflicts[r][c] = true
                            self.conflicts[r2][c2] = true
                        end
                    end
                end
            end
        end
    end
end

function XVBoard:serialize()
    return {
        n               = N,
        box_rows        = self.box_rows,
        box_cols        = self.box_cols,
        grid_id         = self.grid_id,
        dots            = self.dots,
        puzzle          = copyGrid(self.puzzle, N),
        solution        = copyGrid(self.solution, N),
        user            = copyGrid(self.user, N),
        notes           = copyNotes(self.notes, N),
        wrong_marks     = copyGrid(self.wrong_marks, N),
        selected        = { row = self.selected.row, col = self.selected.col },
        difficulty      = self.difficulty,
        reveal_solution = self.reveal_solution,
    }
end

function XVBoard:load(state)
    if not state or not state.puzzle or not state.solution or not state.user then
        return false
    end
    if not validDots(state.dots) then return false end
    self.n        = N
    self.box_rows = 3
    self.box_cols = 3
    self.grid_id  = "9x9"
    self.dots     = state.dots
    self.puzzle      = copyGrid(state.puzzle, N)
    self.solution    = copyGrid(state.solution, N)
    self.user        = copyGrid(state.user, N)
    self.notes       = copyNotes(state.notes, N)
    self.wrong_marks = state.wrong_marks and copyGrid(state.wrong_marks, N) or emptyMarkerGrid(N)
    self.conflicts   = emptyGrid(N)
    self.difficulty  = state.difficulty or DEFAULT_DIFFICULTY
    self.undo_stack  = {}
    if state.selected then
        self.selected = {
            row = math.max(1, math.min(N, state.selected.row or 1)),
            col = math.max(1, math.min(N, state.selected.col or 1)),
        }
    else
        self.selected = { row = 1, col = 1 }
    end
    self.reveal_solution = state.reveal_solution or false
    self:recalcConflicts()
    return true
end

function XVBoard:generate(difficulty, randInt, on_progress)
    randInt = randInt or math.random
    self.difficulty = difficulty or self.difficulty or DEFAULT_DIFFICULTY
    local solution = generateSolvedBoard(N, 3, 3, nil, randInt)
    self.dots = dotsFrom(solution)
    local puzzle = createPuzzle(solution, GEN_LEVEL[self.difficulty] or "hard", N, 3, 3, nil, randInt,
                                on_progress, self:getConstraints())
    self.puzzle          = puzzle
    self.solution        = solution
    self.user            = emptyGrid(N)
    self.notes           = emptyNotes(N)
    self.wrong_marks     = emptyMarkerGrid(N)
    self.selected        = { row = 1, col = 1 }
    self.reveal_solution = false
    self.undo_stack      = {}
    self:recalcConflicts()
end

function XVBoard:isGiven(row, col)
    return self.puzzle[row][col] ~= 0
end

function XVBoard:getWorkingValue(row, col)
    local given = self.puzzle[row][col]
    if given ~= 0 then return given end
    return self.user[row][col]
end

function XVBoard:getDisplayValue(row, col)
    if self.reveal_solution then
        return self.solution[row][col], self:isGiven(row, col)
    end
    if self:isGiven(row, col) then
        return self.puzzle[row][col], true
    end
    local value = self.user[row][col]
    if value == 0 then return nil end
    return value, false
end

function XVBoard:clearUndoHistory()
    self.undo_stack = {}
end

function XVBoard:isConflict(row, col)
    return self.conflicts[row][col]
end

return {
    XVBoard       = XVBoard,
    DEFAULT_DIFFICULTY = DEFAULT_DIFFICULTY,
    LEVELS             = LEVELS,
    GEN_LEVEL          = GEN_LEVEL,
}
