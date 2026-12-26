" Quiet: grey text, only structure is lit, colour only for status.
" The numbers are the terminal's own colours: 8 dark, 4 mid, 7 light, 15 white,
" 1 red, 2 green, 3 yellow, 0 the grey of the current line.
set background=dark
highlight clear
if exists('syntax_on') | syntax reset | endif
let g:colors_name = 'quiet-ui'

function! s:hi(groups, fg, bg, style) abort
  for group in split(a:groups)
    execute 'highlight' group 'term=NONE cterm=' . a:style 'ctermfg=' . a:fg 'ctermbg=' . a:bg 'ctermul=NONE'
  endfor
endfunction

" Code
call s:hi('Normal Identifier Function Operator Delimiter Special PreProc Type', 7, 'NONE', 'NONE')
call s:hi('Statement Title', 15, 'NONE', 'bold')
call s:hi('Constant String Directory Underlined', 4, 'NONE', 'NONE')
call s:hi('Comment NonText SpecialKey Conceal Ignore', 8, 'NONE', 'NONE')
call s:hi('Todo', 3, 'NONE', 'bold')
call s:hi('MatchParen', 15, 8, 'bold')

" Around the text
call s:hi('LineNr SignColumn FoldColumn VertSplit EndOfBuffer', 8, 'NONE', 'NONE')
call s:hi('CursorLineNr', 7, 'NONE', 'NONE')
call s:hi('CursorLine CursorColumn ColorColumn', 'NONE', 0, 'NONE')
call s:hi('Folded StatusLineNC TabLine TabLineFill', 4, 0, 'NONE')
call s:hi('StatusLine TabLineSel WildMenu', 15, 0, 'bold')
call s:hi('ModeMsg MoreMsg Question', 4, 'NONE', 'NONE')
call s:hi('Pmenu PmenuSbar', 4, 0, 'NONE')
call s:hi('PmenuSel PmenuThumb', 0, 7, 'NONE')

" Picked and found
call s:hi('Visual', 0, 7, 'NONE')
call s:hi('Search', 0, 4, 'NONE')
call s:hi('IncSearch CurSearch', 0, 3, 'NONE')

" Status
call s:hi('Error ErrorMsg DiffDelete Removed', 1, 'NONE', 'NONE')
call s:hi('WarningMsg DiffChange Changed', 3, 'NONE', 'NONE')
call s:hi('DiffAdd Added', 2, 'NONE', 'NONE')
call s:hi('DiffText', 3, 'NONE', 'bold')
call s:hi('SpellBad', 1, 'NONE', 'underline')
call s:hi('SpellCap SpellLocal SpellRare', 3, 'NONE', 'underline')
