-- /** game_pkg.vhd
--  * description: a collection of constants and types shared by the game files
--  * to use, state "use work.game_pkg.all" along w/ your IEEE libraries **/

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;

package game_pkg is
 
  type block_type is (Bomb, Empty, Gold, Pickaxe, TNT, Monster, Door, Tunnel, Unbreakable, Boulder, Lives, Shield, Key, Player);
  type direction_type is (Up, Down, Left, Right);

  constant MAP_W : integer := 42;
  constant MAP_H : integer := 26; 
  constant NUM_TILES : integer := MAP_W*MAP_H;
  -- block's index is y * MAP_W + x
  type block_array is array (NUM_TILES - 1 downto 0) of block_type;
  type bomb_array is array(NUM_TILES - 1 downto 0) of integer range 0 to 10;

  -- level maps, 1 - 5
  -- . = empty, * = bomb, G = Gold, P = pickaxe, T = TNT, M = monster,
  -- D = door, U = tunnel, # = unbreakable block, O = breakable,
  -- L = extra lives, S = shield, K = key, @ = player start

  subtype row_t is string(1 to MAP_W);
  type level_text_t is array (0 to MAP_H - 1) of row_t;

  -- constant NUM_LEVELS : integer := 5;
  constant NUM_LEVELS : integer := 3;
  -- constant LEVEL_1_TEXT : level_text_t := (
  --   "........G*........*...M............*......",
  --   ".....................................*....",
  --   "......*..*..*...*.........................",
  --   "...............K....G...G.M......*........",
  --   ".@...........G....*..P....................",
  --   "....*....*.*....*.........*..........*....",
  --   ".............*.*.................*........",
  --   ".......*.........L....***.................",
  --   "..........*..*....**.....*.*.........*....",
  --   "......G.............*....*................",
  --   "..........*...........................D...",
  --   "...................S...G....*.............",
  --   "...*......................*......M........",
  --   ".........*......*..**............*........",
  --   "....................*....*................",
  --   "....................*.....................",
  --   ".............*......................*.*...",
  --   "........*................*...........*....",
  --   "..*P....................*..G...........*..",
  --   "...*.M...............*......*....G..*.....",
  --   "..........................................",
  --   "...G...G...........*......*...............",
  --   "......*...*.....*...................*.....",
  --   ".*.....................S..................",
  --   ".....*..*...*.....................*.......",
  --   ".*M...*....................*.....L.......*"
  -- );
  -- constant LEVEL_2_TEXT : level_text_t := (
  --   "......*..#.*.*...*..#.....*........#......",
  --   ".........#.OG.......#......*.......#......",
  --   ".........#......P.........*........#...G..",
  --   "......M*.#.*...K....#..............#......",
  --   ".........#*.........#..*.****......#......",
  --   ".........#.*..*.*.G.#...........*..#..*...",
  --   ".@....**.#..G.......#*......G......#......",
  --   ".........#*.....T...#.....*........#...D..",
  --   "...*..*..#M*..GO..*.#*..*L*.**.....#......",
  --   ".........#..........#..............#......",
  --   ".*.......#...*......#...*....*.....#...*..",
  --   "....*...............#...........S.........",
  --   "..*......#.......*..#........*.....#......",
  --   "...M.G...#.*........#.G...*........#......",
  --   ".........#....*.....#..........*...#..*...",
  --   "....*....#..........#.........*....#......",
  --   ".*.........*...*..............*...........",
  --   "..*.##*.........L..*......**...*......*...",
  --   "....##.......*#.M..........*..*...........",
  --   "..*##.........#G..*.......................",
  --   "...#............G..........G...*..P......#",
  --   "........................*...............S#",
  --   ".M#..#..............**..............G.....",
  --   "..#..#........*..#.#....T...............G.",
  --   "..*..#...........#.#..*..*.......*..#.....",
  --   ".*...#.*#*.......*.#*.......#....#..#...#*"
  -- );
  -- constant LEVEL_3_TEXT : level_text_t := (
  --   "......*.....OT.*.....*....................",
  --   "....*...........*.*......*......*.........",
  --   "....*..*..........................*..P....",
  --   "....*..*..M.#.#O..*...*..***..............",
  --   "......M*..**#.#...............*...........",
  --   ".....G.**...#P..O*.................#######",
  --   ".@...*OT..*G...OOO..S......*.......#......",
  --   ".....*..**...GOOUOO.*.#..**.....*..#..*.P.",
  --   "....*.*...**...#O*..G.#O*.*M..............",
  --   "..............*.O.....*............#######",
  --   ".....G..*.....*.......*.....T.............",
  --   "..........G....*.M..................*.....",
  --   "....*...*....*..........*..*....G.........",
  --   ".......**..........G.................*....",
  --   "........*...*.............................",
  --   ".........................*....G...........",
  --   "*..G.......**........*.M*......M*..*..*...",
  --   "...................G....*.......#.........",
  --   "............*........*....G*....#...*.....",
  --   "............*...........*.......#.*......*",
  --   "........*.......................*......*..",
  --   ".#.*..............................G.*G..*.",
  --   ".#......*......*.*......*.G*....*.........",
  --   "....*........*#.*....*..........*.#.......",
  --   "......S..*....#...............##..#....P..",
  --   "........*.....#......*..T*....##..#......."
  -- );
  constant LEVEL_4_TEXT : level_text_t := (
    "...*..*.#*..*.T#......#...................",
    "...*....#..M*..#.GP.*.#............*......",
    "....**.*#*....M#.*....#...*...............",
    "...*.*..#*...*....OM.G#*.*......*.........",
    ".......M#*........***.#..*................",
    "...........**.*#*.......L.*....*......*...",
    ".@..OG**#...**.#..OOO.#*..........*###..*.",
    "....**..#..**..#*.OUOO.*S.....*...*.G.....",
    "...*GG........*....O*.#..*........*###....",
    "....*...........*..............*..........",
    "....*....***....*..............*.....*....",
    "....*.......*...........***....*..........",
    "..###.......*..............*.........*....",
    "............*..........G...*..............",
    "......G.....*...........L..*.....G........",
    "............***************...............",
    "..**......*...*......#.*......*....*......",
    ".*.....*.*..*....*...#....#*........*.....",
    "#*.*G...*............#....#.***..*........",
    "#*....*.........*....#....#.....#...*....*",
    "#.....*..*....M*........*.#*....#.........",
    "*.....*........*...............**.**..*T..",
    ".*.......*............*.....*..*......*...",
    "......M........*..*GG.*.....*.............",
    "....#.....*.....***.*...*.......G...P..#.G",
    "....#....#.....S...............*...L.*.#.."
  );
  constant LEVEL_5_TEXT : level_text_t := (
    "....*.#...G......*#T..*.#G..#.............",
    "...*..#*....#..*..#.*...#..L#.............",
    "...**G#...**#....M#***M*#..*#....*.....*..",
    "....*.#.....#*...*#**.......#.......*.....",
    "...*.*#.*...#..*.*#M..*.#O*.#D..........*.",
    "........*..M#*..........#.O*#.....*.......",
    ".@..*P#*.*..#...............#.*.....*#O*..",
    "....S.#G**.*#.K***#O........#.......*#.O..",
    "...*G.#**..*#*...O#**..M#O.O#.............",
    "....*......*..............*...............",
    "....*..*...*..............*...*...........",
    "....*..*...*....***.......*...*...........",
    "....*..*...........*..........*.......*...",
    "..***..*...........*......***.............",
    ".......*....G......*.............G........",
    "............*......*.............*........",
    ".*.....*.....#..........*.........*..#....",
    "...........*.#..*...........*........#*..*",
    ".....G...*...#*......*...............#..*.",
    "....P........#..........*.....*...*...*.*G",
    "...*.*#....*.......**...T.......*.........",
    ".*.#...............#..*.....*.*..S..#*..*.",
    "...#.........*M...*#.M.....*..#.....#***..",
    "*..#*...*..#...*GG.#*.*.......#.....#...*.",
    "..*........#..*...*#..*...L..*#.*.........",
    "...*..*.....*..........*.M#*..#..*...*...."
  );

  type level_list_t is array (0 to NUM_LEVELS - 1) of level_text_t;
  constant LEVEL_TEXTS : level_list_t :=
    -- (LEVEL_1_TEXT, LEVEL_2_TEXT, LEVEL_3_TEXT, LEVEL_4_TEXT, LEVEL_5_TEXT);
    (LEVEL_4_TEXT, LEVEL_5_TEXT);

  -- 4-bit codes for storing blocks in block RAM (map_ram)
  function block_code(b : block_type) return std_logic_vector;
  function code_block(v : std_logic_vector(3 downto 0)) return block_type;

  function char_to_block(c : character) return block_type;
  function to_blocks(t : level_text_t) return block_array;
  function count_bombs(b : block_array) return bomb_array;
  function find_start_x(t : level_text_t) return integer;
  function find_start_y(t : level_text_t) return integer;

  type map_list_t is array(0 to NUM_LEVELS - 1) of block_array;
  type bomb_list_t is array(0 to NUM_LEVELS - 1) of bomb_array;
  type pos_list_t is array(0 to NUM_LEVELS - 1) of integer;

  -- function all_level_maps return map_list_t;
  -- function all_bomb_maps return bomb_list_t; - TODO these MAPS
  function all_start_x return pos_list_t;
  function all_start_y return pos_list_t;

  constant level_map : map_list_t; -- shows what type of block
  constant bomb_map : bomb_list_t; -- lists number of mine neighbors empty blocks have
  constant level_start_x : pos_list_t;
  constant level_start_y : pos_list_t;

  constant level : integer := 0; -- TODO TEMP (levels are 0..4)
  constant SPRITE_SIZE : integer := 15; -- temp, unsure how this will look
  constant SPRITE_SIZE_BITS : integer := SPRITE_SIZE * SPRITE_SIZE * 8; -- 8 bits per pixel
  constant GRID_START_X : integer := 6;-- 5x5 margin, then start generating board... TODO decide
  constant GRID_START_Y : integer := 6;-- 5x5 margin, then start generating board... TODO decide
  constant VGA_WIDTH : integer := 640;
  constant VGA_HEIGHT : integer := 480; 
  constant VGA_PIXELS : integer := VGA_WIDTH*VGA_HEIGHT; 

end package;

package body game_pkg is

  function block_code(b : block_type) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(block_type'pos(b), 4));
  end function;

  function code_block(v : std_logic_vector(3 downto 0)) return block_type is
  begin
    if to_integer(unsigned(v)) > block_type'pos(block_type'high) then
      return Empty;   -- not a valid code
    end if;
    return block_type'val(to_integer(unsigned(v)));
  end function;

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
  function count_bombs(b : block_array) return bomb_array is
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
              if ((y + j) >= 0 and (y + j) < MAP_H and (x + i) >= 0 and (x + i) < MAP_W) then
                if (b((y + j) * MAP_W + x + i) = Bomb) then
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
      r(i) := count_bombs(to_blocks(LEVEL_TEXTS(i)));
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

    
