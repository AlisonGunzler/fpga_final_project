-- sprite_rom.vhd
-- description: the sprites (ROM in sprite_pkg, 15x15 pixels each) in a block
-- RAM. Give it a sprite number and a pixel (x, y); the pixel's palette index
-- (0 = transparent) comes out one clock later. Like all block RAM, the read is
-- registered, so whoever uses it must delay everything else by one clock.

library IEEE;
use IEEE.STD_LOGIC_1164.all;

use work.game_pkg.all;
use work.sprite_pkg.all;

entity sprite_rom is
  port (
    clk       : in  std_logic;
    sprite_id : in  integer range 0 to NUM_SPRITES - 1;
    x         : in  integer range 0 to SPRITE_SIZE - 1;
    y         : in  integer range 0 to SPRITE_SIZE - 1;
    pal_idx   : out integer range 0 to 15 := 0
  );
end entity;

architecture arch of sprite_rom is
  signal sprite_data : rom_t := ROM;   -- a copy of the sprite data, never written: a ROM
  attribute rom_style : string;
  attribute rom_style of sprite_data : signal is "block";
begin
  process (clk)
  begin
    if rising_edge(clk) then
      pal_idx <= sprite_data(sprite_id * SPRITE_SIZE * SPRITE_SIZE + y * SPRITE_SIZE + x);
    end if;
  end process;
end arch;
