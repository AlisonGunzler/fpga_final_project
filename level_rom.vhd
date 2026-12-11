-- level_rom.vhd
-- description: all the levels (level_map and bomb_map in game_pkg) in block
-- RAM, one 8-bit word per tile: bits 3..0 = what's there (block_code),
-- bits 7..4 = how many bombs are around it (for every tile, so a defeated
-- monster's or a picked-up item's floor shows the right number).
-- Address = level * NUM_TILES + tile.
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

  -- bombs in the 8 tiles around tile t of level l
  function bombs_around(l, t : integer) return integer is
    variable n, x, y : integer;
  begin
    n := 0;
    x := t mod MAP_W;
    y := t / MAP_W;
    for dy in -1 to 1 loop
      for dx in -1 to 1 loop
        if (dx /= 0 or dy /= 0) and x + dx >= 0 and x + dx < MAP_W and y + dy >= 0 and y + dy < MAP_H then
          if level_map(l)((y + dy) * MAP_W + x + dx) = Bomb then
            n := n + 1;
          end if;
        end if;
      end loop;
    end loop;
    return n;
  end function;

  function build return rom_t is
    variable r : rom_t;
  begin
    for l in 0 to NUM_LEVELS - 1 loop
      for t in 0 to NUM_TILES - 1 loop
        r(l * NUM_TILES + t) := std_logic_vector(to_unsigned(bombs_around(l, t), 4)) & block_code(level_map(l)(t));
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
