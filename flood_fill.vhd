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
  signal zero : std_logic_vector(NUM_TILES - 1 downto 0);  -- empty w/ no bombs

  type off_t is array (0 to 3) of integer range -1 to 1;
  constant DX : off_t := ( 0, 0, -1, 1); -- up, down, left, right
  constant DY : off_t := (-1, 1,  0, 0);
begin
  -- go through map
  process (block_types)
    variable z : std_logic;
  begin
    for y in 0 to MAP_H - 1 loop
      for x in 0 to MAP_W - 1 loop
        if block_types(y * MAP_W + x) = Empty then
          z := '1';
        else
          z := '0';
        end if;
        for y_o in -1 to 1 loop
          for x_o in -1 to 1 loop
            if (x_o /= 0 or y_o /= 0) and x + x_o >= 0 and x + x_o < MAP_W and 
            y + y_o >= 0 and y + y_o < MAP_H then
              if block_types((y + y_o) * MAP_W + (x + x_o)) = Bomb then
                z := '0';
              end if;
            end if;
          end loop;
        end loop;
        zero(y * MAP_W + x) <= z;
      end loop;
    end loop;
  end process;

  -- flood it
  process (clk)
    variable nxt : std_logic_vector(NUM_TILES - 1 downto 0);
    variable changed : boolean;
    variable j : integer;
  begin
    if rising_edge(clk) then
      case state is
        when S_IDLE | S_DONE =>
          if start = '1' then
            rev <= revealed_in; -- boot up state space w/ start
            state <= S_RUN;
          end if;

        when S_RUN =>
          nxt := rev; -- revealed or not
          changed := false; -- not changed yet

          -- loop through map
          for y in 0 to MAP_H - 1 loop
            for x in 0 to MAP_W - 1 loop
              -- if the current position block has not been revealed and is
              -- empty, then mark it
              if (rev(y * MAP_W + x) = '0' and 
              block_types(y * MAP_W + x) = Empty) then
                for k in 0 to 3 loop
                  -- check if neighbors are over the edge
                  if (x + DX(k) >= 0 and x + DX(k) < MAP_W and
                     y + DY(k) >= 0 and y + DY(k) < MAP_H) then
                    -- update new position
                    j := (y + DY(k)) * MAP_W + (x + DX(k));

                    -- check if that position has been revealed and if it
                    -- has no neighbor
                    if rev(j) = '1' and zero(j) = '1' then
                      -- update the revealed map to show that it's revealed
                      nxt(y * MAP_W + x) := '1';
                      changed := true;
                    end if;

                  end if;
                end loop;
              end if;
            end loop;
          end loop;

          -- update revealed map
          rev <= nxt;

          if not changed then
            state <= S_DONE;
          end if;
      end case;
    end if;
  end process;

  revealed_out <= rev;
  done <= '1' when state = S_DONE else '0';

end arch;
