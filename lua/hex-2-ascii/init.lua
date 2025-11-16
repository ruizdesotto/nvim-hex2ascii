-- hex-ascii.lua
-- Simple Neovim plugin to show ASCII representation of hex text

local M = {}

-- Function to convert hex string to ASCII
local function hex_to_ascii(hex_string)
    -- Remove whitespace and make lowercase
    local clean_hex = hex_string:gsub("%s+", ""):lower()

    -- Check if it's valid hex (only contains 0-9, a-f)
    if not clean_hex:match("^[0-9a-f]*$") then
        return nil, "Invalid hex string"
    end

    -- Check if length is even
    if #clean_hex % 2 ~= 0 then
        return nil, "Hex string must have even number of characters"
    end

    local ascii_result = {}
    local printable_result = {}

    -- Convert pairs of hex digits to ASCII
    for i = 1, #clean_hex, 2 do
        local hex_pair = clean_hex:sub(i, i + 1)
        local byte_val = tonumber(hex_pair, 16)

        if byte_val then
            -- Add actual ASCII character
            table.insert(ascii_result, string.char(byte_val))

            -- Add printable version (show . for non-printable chars)
            if byte_val >= 32 and byte_val <= 126 then
                table.insert(printable_result, string.char(byte_val))
            else
                table.insert(printable_result, ".")
            end
        end
    end

    return table.concat(ascii_result, ""), table.concat(printable_result, "")
end

-- Function to get visual selection
local function get_visual_selection()
    local start_pos = vim.fn.getpos("'<")
    local end_pos = vim.fn.getpos("'>")

    local start_line = start_pos[2]
    local start_col = start_pos[3]
    local end_line = end_pos[2]
    local end_col = end_pos[3]

    local lines = vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)

    if #lines == 0 then
        return ""
    end

    if #lines == 1 then
        return lines[1]:sub(start_col, end_col)
    else
        lines[1] = lines[1]:sub(start_col)
        lines[#lines] = lines[#lines]:sub(1, end_col)
        return table.concat(lines, "\n")
    end
end

local function escape_string(s)
    -- Replace backslash first!
    s = s:gsub("\\", "\\\\")
    -- Replace newlines
    s = s:gsub("\n", "\\n")
    -- Replace carriage return
    s = s:gsub("\r", "\\r")
    -- Replace tabs
    s = s:gsub("\t", "\\t")
    -- Optional: replace other non-printable characters
    s = s:gsub("[%z\1-\31\127]", function(c)
        return string.format("\\x%02X", string.byte(c))
    end)
    return s
end

-- Function to show hex to ASCII conversion in a floating window
local function show_hex_ascii()
    local selection = get_visual_selection()

    if selection == "" then
        vim.notify("No text selected", vim.log.levels.WARN)
        return
    end

    local ascii_text, printable_text = hex_to_ascii(selection)

    if not ascii_text then
        vim.notify("Error: " .. printable_text, vim.log.levels.ERROR)
        return
    end

    -- Create content for the floating window
    local content = {
        "Hex to ASCII Conversion:",
        "========================",
        "",
        "Original hex: " .. selection:gsub("%s+", " "),
        "",
        "ASCII (raw): " .. escape_string(ascii_text),
        "ASCII (printable): " .. printable_text,
        "",
        "Length: " .. #ascii_text .. " bytes"
    }

    -- Calculate window size
    local width = 0
    for _, line in ipairs(content) do
        width = math.max(width, #line)
    end
    width = math.min(width + 4, vim.o.columns - 4)
    local height = #content + 2

    -- Create buffer
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, content)
    vim.api.nvim_buf_set_option(buf, 'modifiable', false)
    vim.api.nvim_buf_set_option(buf, 'filetype', 'hexascii')

    -- Calculate position (center of screen)
    local row = math.floor((vim.o.lines - height) / 2)
    local col = math.floor((vim.o.columns - width) / 2)

    -- Window options
    local opts = {
        relative = 'editor',
        width = width,
        height = height,
        row = row,
        col = col,
        style = 'minimal',
        border = 'rounded',
        title = ' Hex → ASCII ',
        title_pos = 'center'
    }

    -- Create window
    local win = vim.api.nvim_open_win(buf, true, opts)

    -- Set window options
    vim.api.nvim_win_set_option(win, 'winblend', 10)

    -- Close on escape or q
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '<cmd>close<cr>', {noremap = true, silent = true})
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '<cmd>close<cr>', {noremap = true, silent = true})

    -- Auto-close after 10 seconds
    vim.defer_fn(function()
        if vim.api.nvim_win_is_valid(win) then
            vim.api.nvim_win_close(win, true)
        end
    end, 10000)
end

-- Setup function
function M.setup(opts)
    opts = opts or {}

    -- Create user command
    vim.api.nvim_create_user_command('HexToAscii', show_hex_ascii, {
        range = true,
        desc = 'Convert selected hex text to ASCII'
    })

    -- Set up keymap for visual mode
    vim.keymap.set('v', 'k', function()
        -- Exit visual mode first
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<Esc>', true, false, true), 'n', false)
        -- Small delay to ensure visual selection is properly captured
        vim.defer_fn(show_hex_ascii, 10)
    end, {
        desc = 'Convert selected hex to ASCII',
        silent = true
    })

    -- Optional: Add a command for current word under cursor
    vim.keymap.set('n', '<leader>ha', function()
        -- Select current word and convert
        local word = vim.fn.expand('<cword>')
        if word ~= "" then
            local ascii_text, printable_text = hex_to_ascii(word)
            if ascii_text then
                print("Hex: " .. word .. " → ASCII: " .. printable_text)
            else
                vim.notify("Error: " .. printable_text, vim.log.levels.ERROR)
            end
        end
    end, {
        desc = 'Convert word under cursor from hex to ASCII'
    })
end

return M
