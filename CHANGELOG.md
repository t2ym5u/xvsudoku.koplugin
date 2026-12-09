# Changelog

All notable changes to this project will be documented in this file.

## [1.0.3] - 2026-12-09

### Changed
- Picks up sudoku-common 1.17.0: in the board zoom several short drags add
  up.

## [1.0.2] - 2026-12-09

### Changed
- Picks up sudoku-common 1.16.0: on small cells (16×16, and 12×12 on a
  6-inch reader) a zoom shows part of the grid magnified; board refreshes go
  through the screen.

## [1.0.1] - 2026-12-09

### Changed
- Picks up sudoku-common 1.15.0: a Records screen (puzzles solved, best
  times, streaks), Daily Challenge solves counted, and the shared Display
  setting (larger digits, thicker lines, controls on the left in landscape).

## [1.0.0] - 2026-11-30

### Added
- First release: XV Sudoku, 9×9 Sudoku with an X between side-by-side cells
  adding up to 10 and a V between cells adding up to 5, every one shown (a
  pair without a letter adds up to neither). The letters are cell
  constraints of sudoku-common's solver, so the generator digs out the
  clues they make unnecessary. Three levels (about 37, 17 and 3 given
  digits), dug as the family's Easy, Hard and Expert. Hint, notes, undo,
  check, show solution, auto-save.
- Needs sudoku-common 1.14.0 (relations x, v, xv_none).
