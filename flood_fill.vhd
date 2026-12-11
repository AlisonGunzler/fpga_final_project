-- flood_fill.vhd
-- description: if an empty tile is mined, make it so that the connecting
-- tiles (up, down, left, right) that are empty also reveal themselves.
--
-- Each clock, a hidden empty tile is revealed if one of its 4 neighbors is
-- revealed and has no bombs around it (a "zero" tile). It stops when nothing
-- changes.
--
-- open_in says which tiles may be opened (empty, and not flagged), zero_in
-- which tiles are empty with no bombs around them, for the current level; the
-- game keeps them up to date. Each tile needs only a few gates.

library IEEE;
use IEEE.STD_LOGIC_1164.all;

use work.game_pkg.all;

entity flood_fill is
  port (
    clk : in  std_logic; -- clock
    start : in  std_logic; -- start select
    revealed_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- game state
    open_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- may be opened: empty and not flagged
    zero_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- empty, no bombs around
    revealed_out : out std_logic_vector(NUM_TILES - 1 downto 0); -- new game state
    done : out std_logic -- '1' when finished
  );
end entity;

architecture arch of flood_fill is
  type state_t is (S_IDLE, S_RUN, S_DONE);
  signal state : state_t := S_IDLE;

  signal rev : std_logic_vector(NUM_TILES - 1 downto 0) := (others => '0');
  signal nxt : std_logic_vector(NUM_TILES - 1 downto 0);
  -- rz = revealed and zero: the tiles the fill spreads from. Kept in its own
  -- register (updated with rev), so each tile's logic fits in one LUT.
  signal rz  : std_logic_vector(NUM_TILES - 1 downto 0) := (others => '0');

begin
  -- one small piece of logic per tile: the tile's next "revealed" bit
  tiles : for t in 0 to NUM_TILES - 1 generate
    constant X : integer := t mod MAP_W;
    constant Y : integer := t / MAP_W;
  begin
    -- a revealed zero neighbor (on the map) spreads to this tile
    process (rev, rz, open_in)
      variable grow : std_logic;
    begin
      grow := '0';
      if Y > 0         then grow := grow or rz((Y - 1) * MAP_W + X); end if;
      if Y < MAP_H - 1 then grow := grow or rz((Y + 1) * MAP_W + X); end if;
      if X > 0         then grow := grow or rz(Y * MAP_W + X - 1); end if;
      if X < MAP_W - 1 then grow := grow or rz(Y * MAP_W + X + 1); end if;
      if (Y > 0 and X > 0) then grow := grow or rz((Y - 1) * MAP_W + X - 1); end if;
      if (Y < MAP_H - 1 and X > 0) then grow := grow or rz((Y + 1) * MAP_W + X - 1); end if;
      if (Y > 0 and X < MAP_W - 1) then grow := grow or rz((Y - 1) * MAP_W + X + 1); end if;
      if (Y < MAP_H - 1 and X < MAP_W - 1) then grow := grow or rz((Y + 1) * MAP_W + X + 1); end if;
      -- only empty, unflagged tiles open
      nxt(t) <= rev(t) or (grow and open_in(t));
    end process;
  end generate;

  -- flood it
  process (clk)
  begin
    if rising_edge(clk) then
      case state is
        when S_IDLE | S_DONE =>
          if start = '1' then
            rev <= revealed_in; -- boot up state space w/ start
            rz <= revealed_in and zero_in;
            state <= S_RUN;
          end if;

        when S_RUN =>
          rev <= nxt; -- update revealed map
          rz <= nxt and zero_in;
          if nxt = rev then
            state <= S_DONE; -- nothing changed
          end if;
      end case;
    end if;
  end process;

  revealed_out <= rev;
  done <= '1' when state = S_DONE else '0';

end arch;
