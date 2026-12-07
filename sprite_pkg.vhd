/** sprite_pkg.vhd
 * description: create letter + number font for game 
 *              along with player and block sprites.
 *              this is for 15x15 pixel sprites, though 
 *              we can update **/

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use work.game_pkg.all;

package sprite_pkg is
  -- sprite info and functions for alpha-numeric characters
  subtype alphanum_t is std_logic_vector(0 to 34);
  function alphanum5x7(c : character) return alphanum_t;
  function big_char_on(c : character; x, y : integer range 0 to 14) return boolean;
  function digit_char(n : integer range 0 to 9) return character;
  function get_sprite_pixel(
    sprite_id : integer;
    x         : integer range 0 to 14;
    y         : integer range 0 to 14
  ) return sprite_color_t;

  -- sprite info for colors
  subtype sprite_color_t is std_logic_vector(11 downto 0);
  type sprite_palette_t is array(0 to 15) of sprite_color_t;
  constant SPRITE_PALETTE : sprite_palette_t := (
    x"000",   --  0 transparent
    x"000",   --  1 'K', black
    x"EEE",   --  2 'W', white
    x"444",   --  3 'd', dark gray
    x"888",   --  4 'g', gray
    x"BBB",   --  5 'l', light gray
    x"532",   --  6 'b', dark brown
    x"863",   --  7 'B', brown
    x"EB9",   --  8 't', tan
    x"FC2",   --  9 'Y', yellow
    x"FF8",   -- 10 'y', pale yellow
    x"D22",   -- 11 'R', red
    x"F82",   -- 12 'O', orange
    x"4B3",   -- 13 'E', green
    x"37D",   -- 14 'U', blue
    x"639"   -- 15 'P', purple
  );

  -- which sprite to draw for each block type
  function block_sprite(b : block_type) return integer;

  -- the various sprites we want
  constant NUM_SPRITES : integer := 27;

  constant MINER_UP_IDLE : integer := 0; -- up miner sprites
  constant MINER_UP_WALK_1 : integer := 1;
  constant MINER_UP_WALK_2 : integer := 2;
  constant MINER_UP_SHOVEL : integer := 3;

  constant MINER_DOWN_IDLE : integer := 4; -- down miner sprites
  constant MINER_DOWN_WALK_1 : integer := 5;
  constant MINER_DOWN_WALK_2 : integer := 6;
  constant MINER_DOWN_SHOVEL : integer := 7;

  constant MINER_RIGHT_IDLE : integer := 8; -- right miner sprites
  constant MINER_RIGHT_WALK_1 : integer := 9;
  constant MINER_RIGHT_WALK_2 : integer := 10;
  constant MINER_RIGHT_SHOVEL : integer := 11;

  constant BOMB_SPRITE : integer := 12;
  constant EMPTY_SPRITE : integer := 13;
  constant GOLD_SPRITE : integer := 14;
  constant PICKAXE_SPRITE : integer := 15;
  constant MONSTER_SPRITE : integer := 16;

  constant DOOR_SPRITE : integer := 17;
  constant TUNNEL_SPRITE : integer := 18;
  constant UNBREAKABLE_SPRITE : integer := 19;
  constant BREAKABLE_SPRITE : integer := 20;

  constant LIFE_SPRITE : integer := 21;
  constant SHIELD_SPRITE : integer := 22;
  constant TNT_SPRITE : integer := 23;
  constant KEY_SPRITE : integer := 24;
  constant FLAG_SPRITE : integer := 25;
  constant FLOOR_SPRITE : integer := 26;

end package;

package body sprite_pkg is

  function alphanum5x7(c : character) return alphanum_t is
  begin
    case c is
      when '!' => return "00100001000010000100001000000000100";   -- 00100 00100 00100 00100 00100 00000 00100
      when 'A' => return "01110100011000111111100011000110001";   -- 01110 10001 10001 11111 10001 10001 10001
      when 'B' => return "11110100011000111110100011000111110";   -- 11110 10001 10001 11110 10001 10001 11110
      when 'C' => return "01110100011000010000100001000101110";   -- 01110 10001 10000 10000 10000 10001 01110
      when 'D' => return "11110100011000110001100011000111110";   -- 11110 10001 10001 10001 10001 10001 11110
      when 'E' => return "11111100001000011110100001000011111";   -- 11111 10000 10000 11110 10000 10000 11111
      when 'F' => return "11111100001000011110100001000010000";   -- 11111 10000 10000 11110 10000 10000 10000
      when 'G' => return "01110100011000010111100011000101111";   -- 01110 10001 10000 10111 10001 10001 01111
      when 'H' => return "10001100011000111111100011000110001";   -- 10001 10001 10001 11111 10001 10001 10001
      when 'I' => return "01110001000010000100001000010001110";   -- 01110 00100 00100 00100 00100 00100 01110
      when 'J' => return "00111000100001000010000101001001100";   -- 00111 00010 00010 00010 00010 10010 01100
      when 'K' => return "10001100101010011000101001001010001";   -- 10001 10010 10100 11000 10100 10010 10001
      when 'L' => return "10000100001000010000100001000011111";   -- 10000 10000 10000 10000 10000 10000 11111
      when 'M' => return "10001110111010110101100011000110001";   -- 10001 11011 10101 10101 10001 10001 10001
      when 'N' => return "10001110011010110011100011000110001";   -- 10001 11001 10101 10011 10001 10001 10001
      when 'O' => return "01110100011000110001100011000101110";   -- 01110 10001 10001 10001 10001 10001 01110
      when 'P' => return "11110100011000111110100001000010000";   -- 11110 10001 10001 11110 10000 10000 10000
      when 'Q' => return "01110100011000110001101011001001101";   -- 01110 10001 10001 10001 10101 10010 01101
      when 'R' => return "11110100011000111110101001001010001";   -- 11110 10001 10001 11110 10100 10010 10001
      when 'S' => return "01111100001000001110000010000111110";   -- 01111 10000 10000 01110 00001 00001 11110
      when 'T' => return "11111001000010000100001000010000100";   -- 11111 00100 00100 00100 00100 00100 00100
      when 'U' => return "10001100011000110001100011000101110";   -- 10001 10001 10001 10001 10001 10001 01110
      when 'V' => return "10001100011000110001100010101000100";   -- 10001 10001 10001 10001 10001 01010 00100
      when 'W' => return "10001100011000110101101011010101010";   -- 10001 10001 10001 10101 10101 10101 01010
      when 'X' => return "10001100010101000100010101000110001";   -- 10001 10001 01010 00100 01010 10001 10001
      when 'Y' => return "10001100010101000100001000010000100";   -- 10001 10001 01010 00100 00100 00100 00100
      when 'Z' => return "11111000010001000100010001000011111";   -- 11111 00001 00010 00100 01000 10000 11111
      when '0' => return "01110100011001110101110011000101110";   -- 01110 10001 10011 10101 11001 10001 01110
      when '1' => return "00100011000010000100001000010001110";   -- 00100 01100 00100 00100 00100 00100 01110
      when '2' => return "01110100010000100010001000100011111";   -- 01110 10001 00001 00010 00100 01000 11111
      when '3' => return "11110000010000101110000010000111110";   -- 11110 00001 00001 01110 00001 00001 11110
      when '4' => return "00010001100101010010111110001000010";   -- 00010 00110 01010 10010 11111 00010 00010
      when '5' => return "11111100001111000001000011000101110";   -- 11111 10000 11110 00001 00001 10001 01110
      when '6' => return "00110010001000011110100011000101110";   -- 00110 01000 10000 11110 10001 10001 01110
      when '7' => return "11111000010001000100010000100001000";   -- 11111 00001 00010 00100 01000 01000 01000
      when '8' => return "01110100011000101110100011000101110";   -- 01110 10001 10001 01110 10001 10001 01110
      when '9' => return "01110100011000101111000010001001100";   -- 01110 10001 10001 01111 00001 00010 01100
      when others => return (others => '0');
    end case;
  end function;

  function big_char_on(c : character; x, y : integer range 0 to 14) return boolean is
    variable a : alphanum_t;
  begin
    -- the character covers x = 3..12, y = 1..14, with the font pixel being 4x4
    if (x < 3 or x > 12 or y < 1 or y > 14) then
      return false;
    end if;
    a := alphanum5x7(c);
    return a(((y - 1) / 2) * 5 + (x - 3) / 2) = '1';
  end function;

  -- convert from integer to character for bomb count on empty blocks
  function digit_char(n : integer range 0 to 9) return character is
  begin
    return character'val(character'pos('0') + n);
  end function;

  -- convert block type to sprite integer
  function block_sprite(b : block_type) return integer is
  begin
    case b is
      when Bomb => return BOMB_SPRITE;
      when Empty => return FLOOR_SPRITE;
      when Gold => return GOLD_SPRITE;
      when Pickaxe => return PICKAXE_SPRITE;
      when TNT => return TNT_SPRITE;
      when Monster => return MONSTER_SPRITE;
      when Door => return DOOR_SPRITE;
      when Tunnel => return TUNNEL_SPRITE;
      when Unbreakable => return UNBREAKABLE_SPRITE;
      when Boulder => return BREAKABLE_SPRITE;
      when Lives => return LIFE_SPRITE;
      when Shield => return SHIELD_SPRITE;
      when Key => return KEY_SPRITE;
    end case;
  end function;
end package body;

function get_sprite_pixel(
      sprite_id : integer;
      x         : integer range 0 to 14;
      y         : integer range 0 to 14;
      idx       : integer
  ) return sprite_color_t is
      variable palette_idx : integer;
      variable pixval      : sprite_color_t;
  begin
      if sprite_id < 0 or sprite_id >= NUM_SPRITES then
          pixval := SPRITE_PALETTE(0);
      else
          palette_idx := to_integer(unsigned(SPRITES(sprite_id)(y)(x)));
          pixval := SPRITE_PALETTE(palette_idx);
      end if;

      -- Display bomb number if present
      if idx >= 0 and idx < NUM_TILES then
          if bomb_array(idx) = '1' then
              if big_char_on('1', x, y) then
                  pixval := SPRITE_PALETTE(2);
              end if;
          end if;
      end if;

      return pixval;
end function;