/** sprite_pkg.vhd
 * description: create letter + number font for game 
 *              along with player and block sprites.
 *              this is for 30x30 pixel sprites, though 
 *              we can update **/

library IEEE;
use IEEE.STD_LOGIC_1164.all;

package sprite_pkg is
  -- sprite info and functions for alpha-numeric characters
  subtype alphanum_t is std_logic_vector(0 to 34);
  function alphanum5x7(c : character) return alphanum_t;
  function big_char_on(c : character; ix, iy : integer range 0 to 31) return boolean;

  -- sprite info for colors
  subtype sprite_color_t is std_logic_vector(11 downto 0);
  type sprite_palette_t is array(0 to 15) of sprite_color_t;
  constant SPRITE_PALETTE : sprite_palette_t

  -- the various sprites we want
  constant POSE_IDLE : integer := 0; -- idle miner
  constant POSE_SHOVEL : integer := 1; -- miner using shovel
  constant POSE_WALK_1 : integer := 2; -- miner walking
  constant POSE_WALK_2 : integer := 3;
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

  function big_char_on(c : character; x, y : integer range 0 to 31) return boolean is
    variable a : alphanum_t;
  begin
    -- the character covers x = 6..25, y = 2..29, with the font pixel being 4x4
    if (x < 6 or x > 25 or y < 2 or y > 29) then
      return false;
    end if;
    a := alphanum5x7(c);
    return a(((iy - 2) / 4) * 5 + (ix - 6) / 4) = '1';
  end function;
end package body;
