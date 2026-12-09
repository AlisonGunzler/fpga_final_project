-- /** flood_fill.vhd
--  * description: if an empty tile is mined, make it
--  * so that the connecting tiles (up, down, left, right)
--  * that are empty also reveal themselves **/

library IEEE;
use IEEE.STD_LOGIC_1164.all;

use work.game_pkg.all;

entity flood_fill is
  port (
    clk : in  std_logic; -- clock
    start : in  std_logic; -- start select
    block_types : in  block_array;
    revealed_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- game state
    revealed_out : out std_logic_vector(NUM_TILES - 1 downto 0); -- new game state
    done : out std_logic -- '1' when finished
  );
end entity;

architecture arch of flood_fill is
  type state_t is (S_IDLE, S_RUN, S_DONE);
  signal state : state_t := S_IDLE;

  signal rev : std_logic_vector(NUM_TILES - 1 downto 0) := (others => '0');
  signal nxt : std_logic_vector(NUM_TILES - 1 downto 0);

  -- '1' where the level has an empty tile
  function empty_func return std_logic_vector is
    variable m : std_logic_vector(NUM_TILES - 1 downto 0);
  begin
    for t in 0 to NUM_TILES - 1 loop
      if (level_map(level)(t) = Empty) then 
        m(t) := '1'; 
      else 
        m(t) := '0'; 
      end if;
    end loop;
    return m;
  end function;

  -- '1' where the level has an empty tile with no bombs around it
  function zero_func return std_logic_vector is
    variable m : std_logic_vector(NUM_TILES - 1 downto 0);
  begin
    for t in 0 to NUM_TILES - 1 loop
      if (level_map(level)(t) = Empty) and (bomb_map(level)(t) = 0) then 
        m(t) := '1'; 
      else 
        m(t) := '0'; 
      end if;
    end loop;
    return m;
  end function;

  constant EMPTY_T : std_logic_vector(NUM_TILES - 1 downto 0) := empty_func;
  constant ZERO_T : std_logic_vector(NUM_TILES - 1 downto 0) := zero_func;

  type off_t is array (0 to 3) of integer range -1 to 1;
  constant DX : off_t := ( 0, 0, -1, 1); -- up, down, left, right
  constant DY : off_t := (-1, 1,  0, 0);
begin
  tiles : for t in 0 to NUM_TILES - 1 generate
    constant X : integer := t mod MAP_W;
    constant Y : integer := t / MAP_W;

    -- check if neighbor is on map and is empty and unrevealed
    constant UP_OK : boolean := Y > 0 and ZERO_T((Y - 1) * MAP_W + X) = '1';
    constant DOWN_OK : boolean := Y < MAP_H - 1 and ZERO_T((Y + 1) * MAP_W + X) = '1';
    constant LEFT_OK : boolean := X > 0 and ZERO_T(Y * MAP_W + X - 1) = '1';
    constant RIGHT_OK : boolean := X < MAP_W - 1 and ZERO_T(Y * MAP_W + X + 1) = '1';
  begin
    process(rev)
      variable grow : std_logic;
    begin
      grow := '0';
      if (UP_OK) then 
        grow := grow or rev((Y - 1) * MAP_W + X); 
      end if;
        
      if (DOWN_OK) then
        grow := grow or rev((Y + 1) * MAP_W + X); 
      end if;
        
      if (LEFT_OK) then 
        grow := grow or rev(Y * MAP_W + X - 1); 
      end if;
        
      if (RIGHT_OK) then 
        grow := grow or rev(Y * MAP_W + X + 1); 
      end if;
        
      if (EMPTY_T(t) = '1') then
        nxt(t) <= rev(t) or grow;
      else
        nxt(t) <= rev(t);
      end if;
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
            state <= S_RUN;
          end if;

        when S_RUN =>
          rev <= nxt; -- update revealed map
          if nxt = rev then
            state <= S_DONE; -- nothing changed
          end if;
      end case;
    end if;
  end process;

  revealed_out <= rev;
  done <= '1' when state = S_DONE else '0';

end arch;
