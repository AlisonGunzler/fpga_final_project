-- /** sprite_rom.vhd
--  *  description: present more interesting sprites (15x15 for now) **/

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.sprite_pkg.all;

entity sprite_rom is
  port (
    clk     : in  std_logic;
    addr    : in  std_logic_vector(12 downto 0); -- frame(4:0) & row(3:0) & col(3:0)
    rgb_out : out std_logic_vector(11 downto 0); -- 12-bit RGB
    opaque  : out std_logic := '1' -- '0' = transparent pixel
  );
end entity;

architecture arch of sprite_rom is
  
  signal idx : integer range 0 to 15 := 0;

  begin
  process(clk)
  begin
    if rising_edge(clk) then
      -- find sprite if it's valid
      if (to_integer(unsigned(addr)) < NUM_SPRITES * 256) then
        rgb_out <= SPRITE_PALETTE(ROM(to_integer(unsigned(addr))));
      else
        opaque <= '0'; -- no such sprite, so make transparent
      end if;
    end if;
  end process;
end arch;
