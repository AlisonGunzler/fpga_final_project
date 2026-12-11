-- map_ram.vhd

library IEEE;
use IEEE.STD_LOGIC_1164.all;

use work.game_pkg.all;

entity map_ram is
  port (
    clk    : in  std_logic;
    a_addr : in  integer range 0 to NUM_TILES - 1;
    a_we   : in  std_logic;
    a_din  : in  std_logic_vector(8 downto 0);
    a_dout : out std_logic_vector(8 downto 0) := (others => '0');
    b_addr : in  integer range 0 to NUM_TILES - 1;
    b_dout : out std_logic_vector(8 downto 0) := (others => '0')
  );
end entity;

architecture arch of map_ram is
  type ram_t is array (0 to NUM_TILES - 1) of std_logic_vector(8 downto 0);
  signal ram : ram_t := (others => (others => '0'));
  attribute ram_style : string;
  attribute ram_style of ram : signal is "block";
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if a_we = '1' then
        ram(a_addr) <= a_din;
      end if;
      a_dout <= ram(a_addr);
      b_dout <= ram(b_addr);
    end if;
  end process;
end arch;
