/** game_pkg.vhd
 * description: a collection of constants and types shared by the game files
 * to use, state "use work.game_pkg.all" along w/ your IEEE libraries **/

library IEEE;
use IEEE.STD_LOGIC_1164.all;

package game_pkg is

  -- block's index is y * MAP_W + x
  type block_type is (Bomb, Empty, Gold, Pickaxe, TNT, Monster, Door, Tunnel,
                      Unbreakable, Boulder, Lives, Shield, Key);
  type block_array is array (NUM_TILES - 1 downto 0) of block_type;
  type bomb_array is array(NUM_TILES - 1 downto 0) of integer;

  -- level maps, 1 - 5
  -- . = empty, * = bomb, G = Gold, P = pickaxe, T = TNT, M = monster,
  -- D = door, U = tunnel, # = unbreakable block, O = breakable,
  -- L = extra lives, S = shield, K = key, @ = player start

  subtype row_t is string(1 to MAP_W);
  type level_text_t is array (0 to MAP_H - 1) of row_t;

  constant NUM_LEVELS : integer := 5;
  constant LEVEL_1_TEXT : level_text_t := (
    "........G*.............*.....",
    "......*..*..*...*............",
    "...............K....G...G.M..",
    ".@...........G....*..P.......",
    "....*....*.*....*............",
    ".............*.*...........D.",
    ".......*.........L....***....",
    "..........*.......**.....*.*.",
    "....................*....*..."
  );
  constant LEVEL_2_TEXT : level_text_t := (
    "......*..#.*.*..*..#.....*...",
    ".........#.OG......#......*..",
    "...............P.........*...",
    "......M*.#.*..K....#.........",
    ".........#*........#..*.****.",
    ".........#.*.*.*.G.#.......D.",
    ".@....**.#.G.......#*........",
    ".........#*....T...#.....*...",
    "...*..*..#M*.GO..*.#*..*L*.*."
  );
  constant LEVEL_3_TEXT : level_text_t := (
    "......*....KOT.*.....*.......",
    "....*...........*.*......*...",
    "....*..*.....................",
    "....*..*..M.#.#O..*...*..***.",
    "......M*..**#.#............D.",
    ".....G.**...#P...*...........",
    ".@...*OT..*G....O...S......*.",
    ".....*..**...G.OUO..*.#..**..",
    "....*.*...**...#O*..G.#O*.*M."
  );
  constant LEVEL_4_TEXT : level_text_t := (
    "...*..*.#*..*.T#......#......",
    "...*....#..M*..#.GP.*.#....D.",
    "....**.*#*....M#.*....#...*..",
    "...*.*..#*...*....OM.G#*.*...",
    ".......M#*.....K..***.#..*...",
    "...........**.*#*.......L.*..",
    ".@..OG**#...**.#...O..#*...*.",
    "....**..#..**..#*.OUO..*S....",
    "...*GG........*....O*.#......"
  );
  constant LEVEL_5_TEXT : level_text_t := (
    "....*.#...G......*#T..*.#G...",
    "...*..#*....#..*..#.*...#..L.",
    "...**G#...**#....M#***M*#..*.",
    "....*.#.....#*...*#**........",
    "...*.*#.*...#..*.*#M..*.#O*D.",
    "........*..M#*..........#UO*.",
    ".@..*P#*.*..#.....#....*#O*..",
    "....S.#G**.*#.K***#O...*#.O..",
    "...*G.#**..*#*...O#**..M#OUO."
  );

  type level_list_t is array (0 to NUM_LEVELS - 1) of level_text_t;
  constant LEVEL_TEXTS : level_list_t :=
    (LEVEL_1_TEXT, LEVEL_2_TEXT, LEVEL_3_TEXT, LEVEL_4_TEXT, LEVEL_5_TEXT);

  function char_to_block(c : character) return block_type;
  function to_blocks(t : level_text_t) return block_array;
  function find_start_x(t : level_text_t) return integer;
  function find_start_y(t : level_text_t) return integer;

  type map_list_t is array(0 to NUM_LEVELS - 1) of block_array;
  type bomb_list_t is array(0 to NUM_LEVELS - 1) of bomb_array;
  type pos_list_t is array(0 to NUM_LEVELS - 1) of integer;

  function all_level_maps return map_list_t;
  function all_bomb_maps return bomb_list_t;
  function all_start_x return pos_list_t;
  function all_start_y return pos_list_t;

  constant level_map : map_list_t; -- shows what type of block
  constant bomb_map : bomb_list_t; -- lists number of mine neighbors empty blocks have
  constant level_start_x : pos_list_t;
  constant level_start_y : pos_list_t;

  constant SPRITE_SIZE : integer := 15; -- temp, unsure how this will look
  constant SPRITE_SIZE_BITS : integer := SPRITE_SIZE * SPRITE_SIZE * 8; -- 8 bits per pixel
  constant GRID_START_X : integer := 6;-- 5x5 margin, then start generating board... TODO decide
  constant GRID_START_Y : integer := 6;-- 5x5 margin, then start generating board... TODO decide
  constant VGA_WIDTH : integer := 640;
  constant VGA_HEIGHT : integer := 480; 
  constant VGA_PIXELS : integer := VGA_WIDTH*VGA_HEIGHT; 
  constant TILE_ARR_WIDTH : integer := 42;
  constant TILE_ARR_HEIGHT : integer := 16;

  -- breakable block
  constant BREAKABLE_BLOCK_SPRITE_RED : std_logic_vector(SPRITE_SIZE_BITS-1 downto 0) := x"59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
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
  constant BREAKABLE_BLOCK_SPRITE_GREEN : std_logic_vector(SPRITE_SIZE_BITS-1 downto 0) := x"59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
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
  constant BREAKABLE_BLOCK_SPRITE_BLUE : std_logic_vector(SPRITE_SIZE_BITS-1 downto 0) := x"59_59_59_59_59_59_59_59_59_59_59_59_59_59_59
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

package body game_pkg is

  -- convert from characters in level maps to actual blocks
  function char_to_block(c : character) return block_type is
  begin
    case c is
      when '.' | '@' => return Empty;
      when '*' => return Bomb;
      when 'G' => return Gold;
      when 'P' => return Pickaxe;
      when 'T' => return TNT;
      when 'M' => return Monster;
      when 'D' => return Door;
      when 'U' => return Tunnel;
      when '#' => return Unbreakable;
      when 'O' => return Boulder;
      when 'L' => return Lives;
      when 'S' => return Shield;
      when 'K' => return Key;
      when others =>
        report "game_levels_pkg: unknown map character '" & c & "' (used Empty)"
          severity warning;
        return Empty;
    end case;
  end function;

  -- fill in block array with correct blocks from a specific map
  function to_blocks(t : level_text_t) return block_array is
    variable b : block_array;
  begin
    for y in 0 to MAP_H - 1 loop
      for x in 0 to MAP_W - 1 loop
        b(y * MAP_W + x) := char_to_block(t(y)(x + 1));
      end loop;
    end loop;
    return b;
  end function;

  -- fill in bomb array from filled-in block array of level
  function to_blocks(b : block_array) return bomb_array is
    variable bomb_a : bomb_array;
    variable count : integer := 0;
  begin
    for y in 0 to MAP_H - 1 loop
      for x in 0 to MAP_W - 1 loop
        if (b(y * MAP_W + x) /= Empty) then
          count := 10;
        else
          for i in -1 to 1 loop
            for j in -1 to 1 loop
              if ((y + j) > 0 and (y + j) < MAP_H and (x + i) > 0 and (x + i) < MAP_W) then
                if (b((y + j) * MAP_W + x + i) = Mine) then
                  count := count + 1;
                end if;
              end if;
            end loop;
          end loop;
        end if;
        bomb_a(y * MAP_W + x) := count;
        count := 0;
      end loop;
    end loop;
    return bomb_a;
  end function;

  -- from a specific map, return the starting x position
  function find_start_x(t : level_text_t) return integer is
  begin
    for y in 0 to MAP_H - 1 loop
      for x in 0 to MAP_W - 1 loop
        if t(y)(x + 1) = '@' then
          return x;
        end if;
      end loop;
    end loop;
    report "game_levels_pkg: a level has no '@' start (using 0,0)" severity warning;
    return 0;
  end function;

  -- from a specific map, return the starting y position
  function find_start_y(t : level_text_t) return integer is
  begin
    for y in 0 to MAP_H - 1 loop
      for x in 0 to MAP_W - 1 loop
        if t(y)(x + 1) = '@' then
          return y;
        end if;
      end loop;
    end loop;
    return 0;
  end function;

  -- create block arrays for all of the maps
  function all_maps return map_list_t is
    variable r : map_list_t;
  begin
    for i in 0 to NUM_LEVELS - 1 loop
      r(i) := to_blocks(LEVEL_TEXTS(i));
    end loop;
    return r;
  end function;

  -- create bomb neighbor arrays for all maps
  function all_bombs return bomb_list_t is
    variable r : bomb_list_t;
  begin
    for i in 0 to NUM_LEVELS - 1 loop
      r(i) := count_bombs(LEVEL_TEXTS(i));
    end loop;
    return r;
  end function;

  -- find all of the starting x positions
  function all_start_x return pos_list_t is
    variable r : pos_list_t;
  begin
    for i in 0 to NUM_LEVELS - 1 loop
      r(i) := find_start_x(LEVEL_TEXTS(i));
    end loop;
    return r;
  end function;

  -- find all of the starting y positions
  function all_start_y return pos_list_t is
    variable r : pos_list_t;
  begin
    for i in 0 to NUM_LEVELS - 1 loop
      r(i) := find_start_y(LEVEL_TEXTS(i));
    end loop;
    return r;
  end function;

  -- update constants with filled-in block maps
  -- and starting positions for each level
  constant level_map : map_list_t := all_maps;
  constant bomb_map : bomb_list_t := all_bombs;
  constant level_start_x : pos_list_t := all_start_x;
  constant level_start_y : pos_list_t := all_start_y;

end package body;










    
