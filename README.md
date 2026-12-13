# fpga_final_project
A copy of Microsoft's Minesweeper Adventure Mode, playable on an FPGA/VGA display

game_pkg.vhd - A collection of constants and types shared by the game files. It contains functions to initialize the game and build the bomb array. It also holds the preset levels in ascii form. 

sprite_pkg.vhd - A collection of constants and types shared by the vga file. It holds the game's sprites and colors. It also holds functions to draw alphanumeric characters onto a part of the screen and retrieve pixel values at a location on a sprite. 

map_ram.vhd - Implements block RAM storage , as the FPGA's distributed RAM is full without it

sprite_rom.vhd - Retrieves a sprite from block RAM when needed. 

level_rom.vhd - Retrieves pre-set level maps and bomb locations from block RAM when needed.

flood_fill.vhd - Each clock cycle, a hidden empty tile is revealed if one of its 4 neighbors is revealed and has no bombs around it (a "zero" tile). The fill stops once no new blocks can be revealed. 

game.vhd - The file responsible for running the majority of the game. On each button press, it updates the current game state to reflect whether the blocks have been interacted with. It handles movement, mining, and item collection.

vga.vhd - The file responsible for generating the vga display. For each tile in the game's block array, it changes the 15x15 array of pixels to match the block's sprite. It also adds a background, a bottom bar to display item counts, and a start screen. 




