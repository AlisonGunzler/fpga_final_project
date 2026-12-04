/** sprite_rom.vhd
 *  description: present more interesting sprites (30x30 for now) **/

-- working on it --

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.STD_NUMERIC.all;

use work.sprite_pkg.all;

entity sprite_rom is
  port(
    clk : in std_logic;
  );
end entity;

architecture arch of sprite_rom is
  signal 
begin
  process (clk)
  begin
    if rising_edge(clk) then
    end if;
  end process;
end arch;
