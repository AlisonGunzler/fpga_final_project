/** game_pkg.vhd
 * description: a collection of constants and types shared by the game files
 * to use, state "use work.game_pkg.all" along w/ your IEEE libraries **/

library IEEE;
use IEEE.STD_LOGIC_1164.all;

package game_pkg is

  constant MAP_W : integer := 42; -- width
  constant MAP_H : integer := 16; -- height
  constant NUM_TILES : integer := MAP_W * MAP_H;

  -- block's index is y * MAP_W + x
  type block_type is (Bomb, Empty, Gold, Pickaxe, TNT, Monster, Door, Tunnel,
                      Unbreakable, Boulder, Lives, Shield, Key);
  type block_array is array (NUM_TILES - 1 downto 0) of block_type;

  -- im gonna put the level maps here too, will update later
  -- also i intend to just make a map that has the number of bomb / mine
  -- neighbors for each tile, so then we don't need to go through and count
  -- (since it's premade anyways, so it'll always be the same), let me know
  -- if y'all are fine w/ this

  constant SPRITE_SIZE : integer := 15; -- temp, unsure how this will look

  -- breakable block
  constant BREAKABLE_BLOCK_RED : std_logic_vector(SPRITE_SIZE*SPRITE_SIZE-1*8 downto 0) := x"59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                             59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
                                                                                            ";


end package;
