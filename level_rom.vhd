-- level_rom.vhd
-- description: all the levels (level_map and bomb_map in game_pkg) in block
-- RAM, one 8-bit word per tile: bits 3..0 = what's there (block_code),
-- bits 7..4 = how many bombs are around it. Address = level * NUM_TILES + tile.
-- Like all block RAM, the data comes out one clock after the address.

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;

use work.game_pkg.all;

entity level_rom is
  port (
    clk  : in  std_logic;
    addr : in  integer range 0 to NUM_LEVELS * NUM_TILES - 1;
    data : out std_logic_vector(7 downto 0) := (others => '0')
  );
end entity;

architecture arch of level_rom is
  type rom_t is array (0 to NUM_LEVELS * NUM_TILES - 1) of std_logic_vector(7 downto 0);

  function build return rom_t is
    variable r : rom_t;
  begin
    for l in 0 to NUM_LEVELS - 1 loop
      for t in 0 to NUM_TILES - 1 loop
        r(l * NUM_TILES + t) := std_logic_vector(to_unsigned(bomb_map(l)(t), 4)) & block_code(level_map(l)(t));
      end loop;
    end loop;
    return r;
  end function;

  signal levels : rom_t := build;   -- never written: a ROM
  attribute rom_style : string;
  attribute rom_style of levels : signal is "block";
begin
  process (clk)
  begin
    if rising_edge(clk) then
      data <= levels(addr);
    end if;
  end process;
end arch;
