" https://www.rosipov.com/blog/sane-vim-defaults-from-neovim/
" https://codekoalas.com/blog/why-you-should-still-use-neovim
" https://github.com/amix/vimrc/blob/master/vimrcs/basic.vim
" https://danishpraka.sh/2018/06/30/vim-plugins-i-use.html
" https://dev.to/casonadams/ditch-vscode-for-neovim-25ca

" zR • open all folds
" zM • close all folds

let mapleader = ","				" Our free key to prefix custom commands
let localleader = "\\"
let g:plug_shallow=1

" PLUGINS {{{

" https://github.com/junegunn/vim-plug
let data_dir = has('nvim') ? stdpath('data') . '/site' : '~/.vim'
if empty(glob(data_dir . '/autoload/plug.vim'))
  silent execute '!curl -fLo '.data_dir.'/autoload/plug.vim --create-dirs  https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim'
  autocmd VimEnter * PlugInstall --sync | source $MYVIMRC
endif

call plug#begin(stdpath('data') . '/plugged')

" LSP core + convenience installers
Plug 'neovim/nvim-lspconfig'
Plug 'williamboman/mason.nvim'
Plug 'williamboman/mason-lspconfig.nvim'

Plug 'spacedentist/resolve.nvim'

" Core deps
Plug 'nvim-lua/plenary.nvim'

" Treesitter — AST-based editing. Compiles parsers via gcc/clang at :TSUpdate;
" need build-essential on Debian, Xcode CLT on macOS.
"   - AST-based syntax highlighting (more accurate than regex on lua/python/yaml)
"   - AST-aware smart indent
"   - code text objects (vaf = around function, vac = around class)
"   - rainbow-delimiters reads the treesitter tree to color matching brackets
Plug 'nvim-treesitter/nvim-treesitter', {'do': ':TSUpdate'}
Plug 'nvim-treesitter/nvim-treesitter-textobjects', {'branch': 'main'}
Plug 'HiPhish/rainbow-delimiters.nvim'       " uses treesitter

" Toggle soft / hard wrap mode for markdown and txt
" [ow   soft wrap mode
" ]ow   hard wrap mode
" yow   toggle wrap mode
Plug 'andrewferrier/wrapping.nvim'

" UI / Icons / Statusline
Plug 'nvim-tree/nvim-web-devicons'           " replaces ryanoasis/vim-devicons
Plug 'itchyny/lightline.vim'
let g:lightline = {'colorscheme': 'tritium_black'}

" Colorscheme: tritium (github.com/scottstanfield/tritium), a fork of
" Selenized re-derived in OKLCH. Supplies both the colorscheme and the
" lightline themes from one pinned clone; see config/nvim/init.vim's
" COLORS section for how dark/light map to black/white.
Plug 'scottstanfield/tritium', {'rtp': 'nvim'}

" Editing QoL
Plug 'tpope/vim-surround'
Plug 'tpope/vim-commentary'
Plug 'tpope/vim-repeat'
Plug 'tpope/vim-unimpaired'
Plug 'tpope/vim-vinegar'
Plug 'tpope/vim-markdown'
Plug 'kshenoy/vim-signature'
Plug 'nicwest/vim-camelsnek'

" Plug 'lukas-reineke/indent-blankline.nvim'   " replaces yggdroot/indentLine
" lua << EOF
" require('ibl').setup{}
" EOF

Plug 'folke/trouble.nvim'

" Git
Plug 'tpope/vim-fugitive'
Plug 'lewis6991/gitsigns.nvim'      " I like this one

" Terminal / tmux
Plug 'kassio/neoterm'
Plug 'tmux-plugins/vim-tmux'

" TODO: switch to mini.pick
" Fuzzy finder (pick Telescope OR FZF; here we keep Telescope)
Plug 'nvim-telescope/telescope.nvim'
Plug 'nvim-telescope/telescope-fzf-native.nvim', { 'do': 'make' }
Plug 'nvim-telescope/telescope-file-browser.nvim'

" Focused writing / presenting
Plug 'junegunn/goyo.vim'
Plug 'junegunn/limelight.vim'
nmap <leader>tl :Limelight!! 0.7<CR>
Plug 'sotte/presenting.nvim'

Plug 'junegunn/vim-easy-align',		{ 'on': ['<Plug>(EasyAlign)', 'EasyAlign'] }
xmap ga <Plug>(EasyAlign)
vmap ea <Plug>(EasyAlign)
let g:easy_align_delimiters = { ';': {'pattern': ':'}, '>': {'pattern': '>'}, 'a': {'pattern': '<-'}, '<': {'pattern': '<-'}, ':': {'pattern': ':='}}
au FileType markdown vmap <Leader><Bslash> :EasyAlign*<Bar><Enter>


" Markdown / Editorconfig / misc
Plug 'editorconfig/editorconfig-vim'
" (Treesitter handles markdown highlighting well; your markdown options below still apply)

" Code snapshots
Plug 'segeljakt/vim-silicon'

" ANSI color passthrough & terminal highlighting (your projects)
Plug 'powerman/vim-plugin-AnsiEsc'
Plug 'scottstanfield/hlterm'
"Plug 'jalvesaq/hlterm'
Plug 'jalvesaq/colorout', { 'for': 'r' }

" Copilot (if you use it)
" Plug 'github/copilot.vim'

call plug#end()


nnoremap <leader>ff :Telescope find_files<CR>
nnoremap <leader>fg :Telescope live_grep<CR>
nnoremap <leader>fu :Telescope buffers<CR>
nnoremap <leader>fb :Telescope file_browser<CR>
nnoremap <leader>fh :Telescope help_tags<CR>


" -------- SAFE STARTUP GUARDS --------

lua << EOF
vim.api.nvim_create_user_command("H1", function(opts)
    local title = opts.args
    local width = 60
    local cs = (vim.bo.commentstring:gsub("%%s", "")):gsub("%s+$", "")
    local prefix = cs .. " ━━━ " .. title .. " "
    local dashes = math.max(3, width - vim.fn.strdisplaywidth(prefix))
    local line = prefix .. string.rep("━", dashes)
    vim.api.nvim_put({line}, "l", true, true)
end, { nargs = 1 })

vim.api.nvim_create_user_command("H2", function(opts)
    local title = opts.args
    local cs = (vim.bo.commentstring:gsub("%%s", "")):gsub("%s+$", "")
    vim.api.nvim_put({ cs .. " § " .. title }, "l", true, true)
end, { nargs = 1 })

local function safe_require(name)
  local ok, mod = pcall(require, name)
  if ok then return mod end
  return nil
end

hlterm = safe_require('hlterm')
if hlterm then
    hlterm.setup({
        mappings = { send = "<Space>" },
        -- app = { python = "PYTHON_BASIC_REPL=1 python3" },
        app = { python = "ipython  --InteractiveShell.autoindent=False --no-tip --no-confirm-exit" },
    })
end

local resolve = safe_require('resolve')
if resolve then
    resolve.setup()
end

-- Mason: install editor tooling
local mason = safe_require('mason')
if mason then
    mason.setup()

    local mason_lspconfig = safe_require('mason-lspconfig')
    if mason_lspconfig then
        mason_lspconfig.setup({
            ensure_installed = { "tinymist" },
        })
    end

    -- NEW LSP CONFIG STYLE (nvim-lspconfig ≥ 0.11)
    vim.lsp.config("tinymist", {
    filetypes = { "typst" },
    cmd_env = {
        RUST_LOG = "warn",   -- or "error"
    },
    })

    -- Enable the server
    vim.lsp.enable("tinymist")

end

-- Telescope
local telescope = safe_require('telescope')
if telescope then
  pcall(telescope.load_extension, 'fzf')
end

-- Gitsigns
local gitsigns = safe_require('gitsigns')
if gitsigns then
  gitsigns.setup({
    current_line_blame = false,
    update_debounce = 100,
  })
end

-- Trouble
local trouble = safe_require('trouble')
if trouble then
  trouble.setup({})
end

local wrapping = safe_require('wrapping')
if wrapping then
    wrapping.setup()
end

-- nvim-treesitter
local ts = safe_require('nvim-treesitter.configs')
if ts then
  local install = safe_require('nvim-treesitter.install')
  if install then
    install.prefer_git = true
    install.compilers = { "cc", "gcc", "clang" }
  end
  ts.setup({
    ensure_installed = {
      "vim","lua","bash","python","c","cpp",
      "json","yaml","regex"
    },
    sync_install = false,
    auto_install = false,
    highlight = { 
        enable = true, 
        disable = { "markdown" },
        additional_vim_regex_highlighting = false 
    },
    indent = { enable = true },
    textobjects = { select = { enable = true } },
  })
end
EOF

" -------- END GUARDS --------


nnoremap ]c :Gitsigns next_hunk<CR>
nnoremap [c :Gitsigns prev_hunk<CR>
nnoremap <leader>hs :Gitsigns stage_hunk<CR>
nnoremap <leader>hr :Gitsigns reset_hunk<CR>
nnoremap <leader>hp :Gitsigns preview_hunk<CR>

function! CheckForR()
    return executable('R')
endfunction 

" for neovim :checkhealth
let g:loaded_perl_provider = 0
let g:loaded_ruby_provider = 0


" lua << EOF
"     local lsp = require('lspconfig')
"     lsp.pyright.setup({})
"     lsp.clangd.setup({})
"     lsp.r_language_server.setup({})
" EOF


noremap <leader>xx :Trouble diagnostics toggle<CR>


" junegunn/goyo.vim 
let g:goyo_width = 70
nmap <leader>tm :silent Goyo<CR>

" jalvesaq/Nvim-r {{{
" rlang

function! s:customRlangMappings()
	noremap <silent> <Space> :call SendLineToR("stay")<CR><Esc><Home><Down>
	vnoremap <silent> <Space> :call SendSelectionToR("silent", "stay")<cr>
endfunction
augroup nvimr
    autocmd!
    let R_tmpdir = '~$USER/R/tmp'               " TODO: consider removing this
    let R_source_args = 'print.eval=F'
    let R_nvimpager = 'no'
	let R_args = ['--no-save', '--quiet']
	let R_assign = 0
	" let R_auto_start = 1
    "autocmd filetype r call s:customRlangMappings()
augroup END

"autocmd VimLeave * if exists("g:SendCmdToR") && string(g:SendCmdToR) != "function('SendCmdToR_fake')" | call RQuit("nosave") | endif


" }}} Plugin configuration

" INSERT MODE  {{{
" readline: mimic emacs like line-editing in insert-mode
ino <C-A> <Home>
ino <C-E> <End>
ino <C-F> <Right>
ino <C-B> <Left>
ino <C-D> <Del>
" control-K is for diagraphs
" ino <C-K> <Esc>lDa
ino <C-U> <Esc>d0xi
ino <C-Y> <Esc>Pa
ino <C-X><C-S> <Esc>:w<CR>a

inoremap <expr> <C-d> ShowDigraphs()
function! ShowDigraphs()
	digraphs
	call getchar()
	return "\<C-K>"
endfunction

" }}}

" Abbreviations {{{
" digraph list: https://devhints.io/vim-digraphs
" Abbreviations From http://vimcasts.org/episodes/show-invisibles/
" https://www.typography.com/blog/house-of-flying-reference-marks
" *, †, ‡, §, ||, #, **, ††, ‡‡, §§, ||||, ###, ***, †††, ‡‡‡

ab [pm] ±
ab [dagger] †
ab [obelus] †
ab [dagger2] ‡
ab [diesis] ‡
ab [section] §
ab [lozenge] ◊
ab [check] ✓
ab [x] ×
ab [o] ○
ab [.] •
ab [>] ▸
ab [heart] ❤
ab [cmd] ⌘
ab [command] ⌘
ab [shift] ⇧
ab [capslock] ⇪
ab [option] ⌥
ab [ctrl] ⌃
ab [tab] ⇥
ab [interpunct] ·
ab [reference] ※
ab [ellipse] …     
ab [bar] ―
ab [left] ←
ab [right] →
ab [pi] π
ab [PI] Π
ab [Pi] Π
ab [rho] ρ
ab [shrug]	¯\_(ツ)_/¯
ab [yhat] ŷ
ab [space] ␢
ab [degree] ° 
ab [deg] ° 
ab [mu] µ
ab [ss] §
ab [sd] σ
ab [theta] θ
ab [Theta] Θ
ab [sigma] σ
ab [Sigma] Σ
ab [epsilon] ε  
ab [rho] ρ
ab [pi] Π
ab [blank] ␣
ab [Delta] Δ
ab [delta] δ
ab [root] √
ab [square] ²
ab [cube] ³


" }}}


" SETS {{{

set clipboard+=unnamedplus		" Use system clipboard

" Smart pasting: if clipboard has a new line, you likely want ]p
" otherwise paste inline. So cool! Makes pasting snippets easy
lua << EOF
vim.keymap.set('n', 'p', function()
  local reg = vim.fn.getreg('+')
  local regtype = vim.fn.getregtype('+')
  if reg:find('\n') then
    vim.notify('multiline → ]p (regtype was: ' .. regtype .. ')')
    vim.fn.setreg('"', reg, 'l')
    vim.fn.setreg('+', reg, 'l')
    vim.cmd('normal! ]p')
    vim.fn.setreg('"', reg, regtype)
    vim.fn.setreg('+', reg, regtype)
  else
    vim.notify('inline → p (regtype was: ' .. regtype .. ')')
    vim.fn.feedkeys('p', 'n')
  end
end, { noremap = true })
EOF

" Visual block mode, but excluding wrapping whitespace (for clean copy to clipboard)
nnoremap vv ^vg_|

" Vertical Split lighten color of vertical split and remove | bar
" https://stackoverflow.com/questions/9001337/vim-split-bar-styling
set fillchars+=vert:║

set hidden						" switch buffers w/o saving
set undofile

" Long lines get wrapped with this cool symbol
let &showbreak = '↳ '
set breakindent
set breakindentopt=sbr

"""""""""""""""""
" TABS AND SPACES
"""""""""""""""""
set nosmartindent		" explicitly turn off. C-style doesn't work with R comments #
"set smartindent	   " explicitly turn off. C-style doesn't work with R comments #
set nowrap				" do not wrap lines please
set tabstop=4
set softtabstop=4
set expandtab
set shiftwidth=4		" no clue what this does
set shiftround			" if spaces, TAB maps to right spot

" General
set nobackup					" don't let vim backup files
set noswapfile
set nowritebackup				" And again.
set autochdir					" always switch to current dir
set wildmode=list:longest		" Complete files like a shell.
set modeline
set noerrorbells				" No beeping!
set novisualbell				" No flashing either.
set wildignore+=*.jpg,*.gif,*.png,*.git,*.gem,*.zip,*.tar.gz,node_modules,*.pyc

"""""""""""
" UI CONFIG
"""""""""""
let loaded_matchparen=1			" Just use % instead of auto paren matching
set colorcolumn=90				" vertical line at 80 cols
set nostartofline				" Searches leave cursor on same column
set ignorecase					" Case-insensitive searching.
set lazyredraw					" No redraw during macro execution
set number						" Show line numbers.
set cursorline                  " Highlight the current line number
set shortmess=atIF				" stifle the long interrupt prompts
set showmode					" Display the mode you're in.
set smartcase					" But case-sensitive if has caps
set scrolloff=3					" Show 3 lines around cursor (more context)
set noshowmode					" hide the default mode text (e.g. -- INSERT --)
set splitbelow					" more natural to open new splits below
set splitright					" and to the right
set autowrite                   " autosave before :make
"}}}

" MAPS {{{

" 'space' pages down like LESS does
" nnoremap <space> <c-j>
" Make ctrl-6 the same as ctrl-^
nnoremap <c-6> <c-^>
" Flip back to previous file
nnoremap `` <c-^>
nnoremap <leader><leader> <c-^>

" Move visual blocks up/down: it's magic
vnoremap J :m '>+1<CR>gv=gv
vnoremap K :m '<-2<CR>gv=gv


" Capital Y copies to the EOL for consistency with other capital commands
nnoremap Y y$

" Page-up/down with Control harmonizes with vim keys
nmap <C-j> <C-d>
" nmap <C-k> <C-u>
vmap <C-j> <C-d>
vmap <C-k> <C-u>

" Indent and outdent now > and < keep the visual selection
vnoremap > >gv
vnoremap < <gv
vnoremap <Tab> >gv
vnoremap <S-Tab> <gv

" Add the . command to visual mode
vnoremap . :norm.<CR>

" Tabbed Windows g
nnoremap <S-Tab> :tabn<CR>
" nnoremap <Tab> :tabp<CR>
" move easily b/w panes with TAB
nnoremap <Tab> <C-w><C-w>

" Open current Markdown (*.md) file in OS X "Marked" and force redraw
" Unused at the moment
" nnoremap <leader>m :silent !open -a "Marked 2.app" '%:p'<cr> :redraw!<cr>

" Setup vim for C & Makefiles
nnoremap <leader>m :write<CR> :silent make \| cwindow<CR>

" Two quick jk exits insert mode (odd, I know)
inoremap jk <Esc>l

" Change tabs to spaces, or the other way around. Good for Python!
nmap <leader>1 :set et<cr>:retab<cr>
nmap <leader>2 :set noet<cr>:retab!<cr>

nnoremap <silent> <S-Up> :wincmd k<CR>
nnoremap <silent> <S-Down> :wincmd j<CR>
nnoremap <silent> <S-Left> :wincmd h<CR>
nnoremap <silent> <S-Right> :wincmd l<CR>

" keys to quickly resize window/pane splits
" plus and minus (really underscore)
nmap + <C-w>5+
nmap = <C-w>5+
nmap - <C-w>5-
nmap < <C-w>5<
nmap > <C-w>5>
nmap <M-,> <c-w>5<
nmap <M-.> <c-w>5>
nmap <M-w> <c-W>+
nmap <M-s> <c-W>-

" Q for formatting paragraph or selection
vnoremap Q gq
nnoremap Q gqap
nnoremap <C-q> :q<cr>

" Noop remap q for macro recording: I never use it
nnoremap <localleader>q :x<cr>
nnoremap <localleader>w :w<cr>
nnoremap q :x<cr>

" Sane navigation for wrapped lines
nnoremap j gj
nnoremap k gk
"}}}

" TOGGLES {{{

" toggle line wrap
nnoremap <silent> <leader>tw :set invwrap<CR>:set wrap?<CR>

" Toggle invisible whiteSpace ¬ ¶
nnoremap <leader>i :set list!<CR>
set listchars=eol:¬,tab:▸\.,trail:▫,nbsp:_,extends:»,precedes:«




" Toggle Line numbers on/off
nmap <silent> <leader>tn :set invnumber<CR>

" Toggle the visibility of the bar by changing the color (for screenshots).
" ctermfg alone is a no-op under termguicolors, so guifg is set alongside it.
let g:toggle_split = 0
function! ToggleSplit()
	if g:toggle_split
		highlight VertSplit ctermfg=grey guifg=grey
		let g:toggle_split=0
	else
		highlight VertSplit ctermfg=white guifg=white
		let g:toggle_split=1
	endif
endfunction
noremap <leader>ts :call ToggleSplit()<CR>

" Highlight current line and column
nnoremap <leader>c :set cursorcolumn!<CR>
nnoremap <leader>l :set cursorline!<CR>

function! ToggleFolds()
	if &foldlevel > 0
		set foldlevel=0
	else
		set foldlevel=3
	endif
endfunction
nnoremap zz :call ToggleFolds()<cr>

"}}}

" OBSOLETE; kept for historical reasons{{{
"nnoremap <silent> q <space>
"nnoremap vv ^vg_|		 " Select current line, excluding indents (great for copying to clipboard)
"noremap K <Esc>|		 " Disable K from looking stuff up
"noremap H ^|			" Use capital H/L for first/last non-whitespace character on line
"noremap L g_

" split window vertically into two linked columns--very cool
noremap <silent> <leader>vs :<C-u>let @z=&so<CR>:set so=0 noscb<CR>:bo vs<CR>Ljzt:setl scb<CR><C-w>p:setl scb<CR>:let &so=@z<CR>
" map q <Nop>
" I rarely use macros, but I accidentally hit q all the time

"}}}

" NEOVIM terminal commands {{{

if has('nvim')

function! OpenTerminal()
  split term://zsh
  resize 10
endfunction
nnoremap <c-n> :call OpenTerminal()<CR>

cnoremap Wq wq
cnoremap Qa qa

" Easily get out of neovim Terminal mode
tnoremap <Esc> <C-\><C-n>
"tnoremap <Esc><Esc> <C-\><C-n><C-w>k

" " Meta key ⌥	mappings
" tnoremap <M-h> <C-\><C-N><C-w>h
" tnoremap <M-j> <C-\><C-N><C-w>j
" tnoremap <M-k> <C-\><C-N><C-w>k
" tnoremap <M-l> <C-\><C-N><C-w>l
" inoremap <M-h> <C-\><C-N><C-w>h
" inoremap <M-j> <C-\><C-N><C-w>j
" inoremap <M-k> <C-\><C-N><C-w>k
" inoremap <M-l> <C-\><C-N><C-w>l
" nnoremap <M-h> <C-w>h
" nnoremap <M-j> <C-w>j
" nnoremap <M-k> <C-w>k
" nnoremap <M-l> <C-w>l
" nnoremap <M-t> :split term://zsh

au TermOpen * setlocal nonumber norelativenumber
au BufEnter * if &buftype == 'terminal' | :startinsert | endif
endif

"}}}

" Folding {{{

" default to all folds open
set foldlevel=99
" Folded highlight comes from tritium's colorscheme (blue fg on bg_1),
" background-aware and consistent across variants - no override needed.
set foldmethod=marker
" rlang
" nnoremap <silent> <space> @=(foldlevel('.')?'za':"\<Space>")<CR>
" vnoremap <space> zf
"}}}

" AUTOGROUPS {{{

" https://asciinema.org/a/kE1398clJWRPPhk3lWbtvbanF

" Presentation mode
" use <left> and <right> to navigate the slides
" https://github.com/plasticboy/vim-markdown Makes folds by sections (among many other things)
" https://github.com/junegunn/goyo.vim Distraction-free writing (and reading) in Vim

function! s:enter_presentation()
	" increase conceal level
	set conceallevel=3
	" open first fold
	normal ggzo
	" add navigation
	" C-n next slide
		" zc - close current fold
		" zj - move to the next
		" zo - and open it
		" [z - move to the start of the current fold
		" j  - move the cursor out of the way
	nnoremap <buffer> <right> zczjzo[z<esc>j
	" C-p previous slide
		" zc - close current fold
		" zk - move to the previous
		" zo - and open it
		" [z - move to the start of the current fold
		" j  - move the cursor out of the way
	nnoremap <buffer> <left> zczkzo[zj
endfunction

function! s:exit_presentation()
	" reset conceal level
	set conceallevel=0
	nunmap <buffer> <left>
	nunmap <buffer> <right>
endfunction

autocmd! User GoyoEnter nested call <SID>enter_presentation()
autocmd! User GoyoLeave nested call <SID>exit_presentation()

nnoremap <buffer> <Right> :n<cr>
nnoremap <buffer> <Left> :N<cr>

" Check spelling: [s ]s z= zg
augroup markdown
	autocmd!
	autocmd Filetype markdown setlocal nospell spelllang=en_us
	autocmd filetype markdown set conceallevel=0
	autocmd filetype markdown set cursorline
augroup END

let g:toggle_conceal = 0
function! ToggleConceal()
    if g:toggle_conceal
        set conceallevel=0
        let g:toggle_conceal=0
    else
        set conceallevel=2
        let g:toggle_conceal=2
    endif
endfunction
noremap <leader>tc :call ToggleConceal()<CR>

" don't continue comments on o/O
" r — insert comment leader after pressing Enter in insert mode
" o — insert comment leader after pressing o or O in normal mode
autocmd BufEnter * setlocal formatoptions-=o

" buffers
" https://dev.to/nickjj/writing-and-previewing-markdown-in-real-time-with-vim-8-3icf

augroup yaml_syntax
	autocmd!
	autocmd BufNewFile,BufReadPost *.{yaml,yml} set filetype=yaml
	autocmd FileType yaml setlocal ts=2 sts=2 sw=2 expandtab
augroup END

augroup templates
	autocmd!
	autocmd BufNewFile *.html	 0r ~/.config/nvim/templates/template.html
augroup END

augroup asm
    autocmd!
	autocmd BufNewFile,BufReadPost *.s set filetype=asm
	autocmd BufNewFile,BufReadPost *.s let g:rplugin_disabled = 1
augroup END


" Wrapping autocmd in a group per http://bit.ly/15wKRrM
augroup my_au
	autocmd!
	"	 au FileType python setlocal expandtab ts=2 sw=2 sts=2
	au FileType make setlocal noexpandtab

	" place this after plugins have loaded
	" Set textwidth like a boss http://blog.ezyang.com/2010/03/vim-textwidth/
	au FileType text,markdown setlocal textwidth=90 colorcolumn=90
	au FileType stylus,jade set tabstop=2|set softtabstop=2|set shiftwidth=2|set expandtab
	"au FileType javascript set tabstop=4|set shiftwidth=4|set expandtab
	au FileType javascript set tabstop=2|set shiftwidth=2|set expandtab
	au FileType r set ts=2 softtabstop=2 shiftwidth=2 expandtab
	au FileType zsh set tabstop=4|set shiftwidth=4|set expandtab

	au BufEnter *.tsv set tabstop=14 softtabstop=14 shiftwidth=14 noexpandtab

	" PEP8 has defined the proper indentation for Python
	au BufNewFile,BufRead *.py set tabstop=4 softtabstop=4 shiftwidth=4 textwidth=90 expandtab fileformat=unix

	" Turn off line wrapping when working on HTML files
	au BufNewFile,BufRead *.html setlocal nowrap

	" Go into insert mode when entering terminal
	" au BufEnter * if &buftype == 'terminal' | :startinsert | endif
augroup END


" Restore the cursor location from last edit position (see :help restore-cursor)
augroup RestoreCursor
    autocmd!
    autocmd BufReadPre * autocmd FileType <buffer> ++once
    \ let s:line = line("'\"")
    \ | if s:line >= 1 && s:line <= line("$") && &filetype !~# 'commit'
    \      && index(['xxd', 'gitrebase'], &filetype) == -1
    \ |   execute "normal! g`\""
    \ | endif
augroup END

" }}}

" Markdown and Word processing mode {{{
" Go into WordProcessorMode when typing Markdown paragraphs: <leader>0
" http://www.drbunsen.org/writing-in-vim/
" Install formd: npm install -g @seth-brown/formd

nnoremap <leader>t0 :silent call WordProcessorMode()
func! WordProcessorMode()
	setlocal tw=80
	setlocal formatoptions=1t
	setlocal noexpandtab
	setlocal spell spelllang=en_us
	set complete+=s
	setlocal wrap
	setlocal linebreak
endfu

nnoremap <silent><leader>vv :Goyo<cr>:set linebreak<cr>:set wrap<cr>

function! Formd(option)
	:let save_view = winsaveview()
	:let flag = a:option
	:if flag == "-r"
		:%! formd -r
	:else
		:%! formd -i
	:endif
	:call winrestview(save_view)
endfunction

" Toggle hyperlinks in Markdown on/off
nnoremap <leader>fi :call Formd("-i")<CR>
nnoremap <leader>fr :call Formd("-r")<CR>

noremap <silent> <leader>om :call OpenMarkdownPreview()<cr>

function! OpenMarkdownPreview() abort
  if exists('s:markdown_job_id') && s:markdown_job_id > 0
	call jobstop(s:markdown_job_id)
	unlet s:markdown_job_id
  endif
  let s:markdown_job_id = jobstart('grip ' . shellescape(expand('%:p')))
  if s:markdown_job_id <= 0 | return | endif
  call system('open http://localhost:6419')
endfunction

"}}}

" Navigate quickfix list with ease
nnoremap <silent> [q :cprevious<CR>
nnoremap <silent> ]q :cnext<CR>

" COLORS {{{

" colorscheme stuff has to go afer plug
" https://github.com/junegunn/vim-plug/wiki/faq#im-getting-cannot-find-color-scheme--does-vim-plug-support-color-schemes

" Follow the terminal's own background: Ghostty reports it via OSC 11 and
" Neovim >= 0.10 keeps 'background' in sync automatically (incl. live
" updates when Ghostty flips with macOS light/dark mode). We just react to
" that by swapping colorscheme, instead of hardcoding dark.
"
" tritium's own colorscheme (nvim/colors/tritium.lua in that repo) maps
" &background dark->black, light->white to match this dotfiles' Ghostty
" config (theme = dark:tritium-black,light:tritium-white) and bakes the
" transparent background, magenta cursor and italic comments directly into
" its highlight table -- so those three survive every :colorscheme call,
" including this one firing on a background flip, with no separate
" override step needed here. This function's only remaining job is
" swapping which lightline theme is active to match.
function! s:ApplyBackgroundColorscheme()
    colorscheme tritium
    if &background ==# 'light'
        let g:lightline.colorscheme = 'tritium_white'
    else
        let g:lightline.colorscheme = 'tritium_black'
    endif
    if exists('*lightline#init')
        silent! call lightline#init()
        silent! call lightline#colorscheme()
    endif
endfunction

if has('termguicolors')
	set termguicolors
endif

if $TERM_PROGRAM ==# 'Apple_Terminal'
  " Apple_Terminal can't do OSC 11 / termguicolors, so skip tritium
  " entirely rather than let the autocmd below re-apply and clobber this.
  set notermguicolors
  colorscheme desert
else
    try
        call s:ApplyBackgroundColorscheme()
    catch
        colorscheme slate
    endtry

    augroup FollowTerminalBackground
        autocmd!
        autocmd OptionSet background call s:ApplyBackgroundColorscheme()
    augroup END
endif

" Manual fallback: Ghostty reports light/dark live via DEC mode 2031, and
" Neovim should pick that up on its own -- but if it ever doesn't, flip
" 'background' by hand and the same autocmd above will recolor everything.
nnoremap <silent> <leader>tb :let &background = (&background ==# 'dark' ? 'light' : 'dark')<CR>

" Hide the Magenta with ,/
nnoremap <silent> <leader>/ :set hlsearch! hlsearch?<CR>

augroup RestoreCursorShapeOnExit
  autocmd!
  autocmd VimLeave * set guicursor=a:block-blinkon0
augroup END

" Start with a clean definition
set guicursor=

set guicursor+=n-v-c:block          " Normal, Visual, and Command-line modes → block cursor
set guicursor+=i-ci-ve:ver45        " Insert, CLI Insert, Visual-Exclusive → vertical bar (25% width)
set guicursor+=r-cr:hor20           " Replace and CLI Replace → horizontal bar (20% height)
set guicursor+=o:hor50              " Operator-pending → horizontal bar (50% height)

" All modes → blink timing and highlight groups
"   blinkwait700  → wait 700 ms before blinking starts
"   blinkoff400   → cursor off 400 ms
"   blinkon250    → cursor on 250 ms
"   Cursor/lCursor → highlight groups for active/inactive cursor
set guicursor+=a:blinkwait700-blinkoff400-blinkon250-Cursor/lCursor

" Showmatch mode → block cursor, faster blink timing
set guicursor+=sm:block-blinkwait175-blinkoff150-blinkon175
set showmatch

" }}}

" Italic comments: tritium's colorscheme already sets this (and re-sets
" it on every background flip); t_ZH/t_ZR are legacy Vim termcap options
" that Neovim ignores entirely.

" CAPSLOCK {{{
  " Insert and command-line mode Caps Lock.
  " Lock search keymap to be the same as insert mode.
  set imsearch=-1
  " Load the keymap that acts like capslock.

try
	set keymap=insert-only_capslock
	" Turn it off by default.
	set iminsert=0
	" kill capslock when leaving insert mode
	autocmd InsertLeave * set iminsert=0
	let b:keymap_name="CAPS"
	" set statusline^=%k rendered this via the native statusline, but
	" lightline overwrites it - this was a no-op. Surfaced as a lightline
	" component instead (see g:lightline.component / active.left below).
	function! LightlineKeymap()
		return &iminsert ? get(b:, 'keymap_name', '') : ''
	endfunction
	let g:lightline.component = {'keymap': '%{LightlineKeymap()}'}
	let g:lightline.active = {'left': [['mode', 'paste'], ['keymap', 'readonly', 'filename', 'modified']]}
catch
endtry

" }}}

"function! UpdateCFlags()
"	let l:pkg_config_files = system("pkg-config --cflags libczmq libzmq protobuf libprotobuf-c fmt CLI11")
"	let g:ale_c_clang_options = l:pkg_config_files
"	let g:ale_c_gcc_options = l:pkg_config_files
"	let g:ale_cpp_cc_options = l:pkg_config_files
"endfunction

""autocmd FileType c call UpdateCFlags()

"let g:ale_c_parse_makefile = 1
"let g:ale_cpp_parse_makefile = 1
"let g:ale_echo_msg_error_str = 'E'
"let g:ale_echo_msg_format = '[%linter%] %s [%severity%]'
"let g:ale_echo_msg_warning_str = 'W'
"let g:ale_fixers = { 'javascript': ['eslint'] }
"let g:ale_fix_on_save = 1
""let g:ale_linters = {'c': ['gcc'], 'cpp': ['clang', 'g++'], 'javascript': ['eslint'] }
"let g:ale_linters = {'c': ['gcc'], 'cpp': ['clang', 'g++'], 'python': ['flake8'], 'r': ['lintr'], 'javascript': ['eslint'] }
"let g:ale_cpp_clang_options = '-std=c++20'
"let g:ale_cpp_gcc_options = '-std=gnu++20'
"let g:ale_python_flake8_options = '--max-line-length 88 --extend-ignore=E203'
"let g:ale_sign_error = '>>'
"let g:ale_sign_warning = '--'

let g:csv_default_delim=','

set nospell

" listchars markers (tab/trail/eol, see 'listchars' above) in bright
" yellow so they stand out from tritium's default dim_0. Needs to survive
" the colorscheme re-applying on a background flip, so it's reapplied by
" the same autocmd that calls s:ApplyBackgroundColorscheme() rather than
" set once here. "Tab" and "Trailing" below are not real Neovim highlight
" groups (listchars only reads Whitespace/NonText) - dropped as no-ops.
function! s:ApplyListcharsHighlight()
    highlight Whitespace guifg=Yellow ctermfg=Yellow gui=bold cterm=bold
    highlight NonText    guifg=Yellow ctermfg=Yellow gui=bold cterm=bold
endfunction
call s:ApplyListcharsHighlight()
augroup ListcharsHighlight
    autocmd!
    autocmd ColorScheme tritium call s:ApplyListcharsHighlight()
augroup END

" helper to debug what is setting indent options
command! ShowIndent verbose set et? ts? sw? sts? indentexpr?

if has('nvim')
lua << EOF
  -- Rainbow-delimiter colors sourced from tritium's own exported palette
  -- (_G.tritium.colors, set by nvim/colors/tritium.lua in that repo) rather
  -- than a hardcoded hex table, so these track whichever of the four
  -- variants is actually on screen instead of only ever picking between
  -- Selenized's plain dark/light. Fires on ColorScheme tritium, the same
  -- event the rest of this file's color overrides key off, instead of a
  -- separate OptionSet background handler racing against it.
  local function apply_rainbow_delimiters()
    local c = _G.tritium and _G.tritium.colors
    if not c then return end
    local set = vim.api.nvim_set_hl
    set(0, "RainbowDelimiterRed",    { fg = c.red })
    set(0, "RainbowDelimiterYellow", { fg = c.yellow })
    set(0, "RainbowDelimiterBlue",   { fg = c.blue })
    set(0, "RainbowDelimiterOrange", { fg = c.orange })
    set(0, "RainbowDelimiterGreen",  { fg = c.green })
    set(0, "RainbowDelimiterViolet", { fg = c.violet })
    set(0, "RainbowDelimiterCyan",   { fg = c.cyan })
  end

  apply_rainbow_delimiters()
  vim.api.nvim_create_autocmd("ColorScheme", {
    pattern = "tritium",
    callback = apply_rainbow_delimiters,
  })
EOF
endif

