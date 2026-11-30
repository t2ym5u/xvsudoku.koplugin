# xvsudoku.koplugin

An XV Sudoku plugin for [KOReader](https://github.com/koreader/koreader).

## Screenshot

![Screenshot](images/xvsudoku.png)

## Rules

Classic 9×9 Sudoku rules, and letters between side-by-side cells: an **X**
joins two digits that add up to 10, a **V** two that add up to 5. Every X and
V is shown, so two side-by-side cells without a letter add up to neither. The
letters are part of the puzzle: far fewer digits are given than in a classic
Sudoku, and the grid has a single solution only with them.

## Features

- **Three difficulty levels** — about 37, 17 and 3 given digits; every
  puzzle is solved by reasoning alone, the letters included (sudoku-common's
  logic solver reads them), never by guessing
- **Hint** — names the row, column or box that is about to give, then the
  technique, then fills the cell
- **Check** flags two digits that break their letter, or that add up to 10
  or 5 without one
- **Notes**, **Undo**, **Show solution**, **auto-save**

## Installation

1. Download `xvsudoku.koplugin.zip` from the [latest release](../../releases/latest).
2. Extract it into KOReader's `plugins/` directory.
3. Restart KOReader.
4. Open the menu → **Tools** → **Games** → **Sudoku** → **XV Sudoku**.
