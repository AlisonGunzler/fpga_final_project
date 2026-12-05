/** sprite_rom.vhd
 *  description: present more interesting sprites (15x15 for now) **/

-- working on it --

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;

use work.sprite_pkg.all;

entity sprite_rom is
  port(
    clk : in std_logic;
    addr : in std_logic_vector(9 downto 0); -- concatenate row(4 downto 0) and col(4 downto 0)
    rgb_out : out std_logic_vector(11 downto 0) -- 12-bit RGB
  );
end entity;

architecture arch of sprite_rom is
  type rom_t is array (0 to NUM_SPRITES*256 - 1) of integer range 0 to 15;
  constant ROM : rom_t := ( );

    
  begin
  process (clk)
  begin
    if rising_edge(clk) then
      rgb_out <= ROM(to_integer(unsigned(addr)));
    end if;
  end process;
end arch;
