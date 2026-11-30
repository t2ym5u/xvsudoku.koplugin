local _dir = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])") or "./"
local function lrequire(name)
    local key = _dir .. name
    if not package.loaded[key] then
        package.loaded[key] = assert(loadfile(_dir .. name .. ".lua"))()
    end
    return package.loaded[key]
end
local function lrequire_common(name)
    local key = _dir .. "common/" .. name
    if not package.loaded[key] then
        package.loaded[key] = assert(loadfile(_dir .. "common/" .. name .. ".lua"))()
    end
    return package.loaded[key]
end

local Device          = require("device")
local Menu            = require("ui/widget/menu")
local UIManager       = require("ui/uimanager")
local _               = require("i18n")
local T               = require("ffi/util").template

local XVBoardWidget = lrequire("board_widget")

local common          = lrequire_common("base_screen")
local BaseScreen      = common.BaseScreen
-- Three levels (see board.lua), not the family's four.
local DIFFICULTY_ORDER  = lrequire("board").LEVELS
local DIFFICULTY_LABELS = common.DIFFICULTY_LABELS
local generateWithProgress = common.generateWithProgress

local DeviceScreen = Device.screen

local GAME_RULES_EN = _([[
XV Sudoku — Rules

Classic Sudoku rules apply:
• Fill the 9×9 grid with 1–9; each row, column and 3×3 box contains each digit exactly once.

Letters between two side-by-side cells:
• X: the two digits add up to 10 (1 and 9, 2 and 8, 3 and 7, 4 and 6);
• V: the two digits add up to 5 (1 and 4, 2 and 3).

Every X and V is shown: two side-by-side cells without a letter add up to neither 10 nor 5. The letters are part of the puzzle: there are far fewer given digits than in a classic Sudoku, and the grid has a single solution only with them. It is always found by reasoning alone.]])

local GAME_RULES_FR = [[
Sudoku XV — Règles

Les règles du Sudoku classique s'appliquent :
• Remplissez la grille 9×9 avec les chiffres 1 à 9 ; chaque ligne, colonne et carré 3×3 contient chaque chiffre exactement une fois.

Lettres entre deux cases voisines :
• X : les deux chiffres font 10 ensemble (1 et 9, 2 et 8, 3 et 7, 4 et 6) ;
• V : les deux chiffres font 5 ensemble (1 et 4, 2 et 3).

Tous les X et V sont affichés : deux cases voisines sans lettre ne font ni 10 ni 5. Les lettres font partie de l'énigme : il y a bien moins de chiffres donnés que dans un Sudoku classique, et la grille n'a une seule solution qu'avec elles. Elle se trouve toujours par le raisonnement seul.
]]

local XVScreen = BaseScreen:extend{}

function XVScreen:buildLayout()
    local title_bar = self:buildTitleBar(_("XV Sudoku"), function()
        return {
            { text = _("New game"),                  callback = function() self:onNewGame() end },
            { text = self:getDifficultyButtonText(), callback = function() self:openDifficultyMenu() end },
            { text = self.board:isShowingSolution() and _("Hide solution") or _("Show solution"),
              callback = function() self:toggleSolution() end },
            self:makeRulesButtonConfig(GAME_RULES_EN, GAME_RULES_FR),
        }
    end)
    local controls = self:buildKeypadControls()
    self.board_widget = XVBoardWidget:new{
        board              = self.board,
        max_size           = self:getBoardMaxSize(title_bar, controls),
        onSelectionChanged = function() self:updateStatus() end,
    }
    self:placeBoard(title_bar, self.board_widget, controls)
    self:ensureShowButtonState()
    self:updateNoteButton()
    self:updateUndoButton()
    self:updateDigitButtons()
    self:updateDifficultyButton()
    self:updateStatus()
end

function XVScreen:getDifficultyButtonText()
    local label = DIFFICULTY_LABELS[self.board.difficulty] or self.board.difficulty
    return T(_("Difficulty: %1"), label)
end

-- The solver's pair step, named for this game's marks in hints.
function XVScreen:techniqueLabel(technique)
    if technique == "kropki" then return _("the X and V between cells") end
    return BaseScreen.techniqueLabel(self, technique)
end

function XVScreen:openDifficultyMenu()
    local menu
    local function selectDifficulty(level)
        if level ~= self.board.difficulty then
            generateWithProgress(self.board, level)
            self.plugin:saveState()
            self.board_widget:refresh()
            self:ensureShowButtonState()
            self:updateDigitButtons()
            self:updateStatus(T(_("Started a %1 game."), DIFFICULTY_LABELS[level] or level))
        else
            self:updateStatus()
        end
        self:updateDifficultyButton()
        if menu then UIManager:close(menu) end
        return true
    end
    local items = {}
    for _, level in ipairs(DIFFICULTY_ORDER) do
        items[#items + 1] = {
            text    = DIFFICULTY_LABELS[level] or level,
            checked = (level == self.board.difficulty),
            callback = function() return selectDifficulty(level) end,
        }
    end
    menu = Menu:new{
        title    = _("Select difficulty"),
        item_table = items,
        width    = math.floor(DeviceScreen:getWidth() * 0.7),
        height   = math.floor(DeviceScreen:getHeight() * 0.9),
        disable_footer_padding = true,
        show_parent = self,
    }
    UIManager:show(menu)
end

return XVScreen
