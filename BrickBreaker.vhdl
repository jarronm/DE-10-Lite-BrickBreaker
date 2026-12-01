constant COLS : natural := 40;
constant ROWS : natural := 30;

type brick_grid is array(0 to ROWS, 0 to COLS) of std_logic;

signal active_bricks : brick_grid := (others => (others => '1'));

type brickSprite is array (0 to 7, 0 to 15) of std_logic_vector(11 downto 0);
-- Each 12 bit vector contains all the RGB values: (0000[R] 0000[G] 0000[B])
constant BRICK : brickSprite := (
	(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
	(x"FFF", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02"),
	(x"FFF", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02"),
	(x"FFF", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02"),
	(x"FFF", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02"),
	(x"FFF", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02"),
	(x"FFF", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02"),
	(x"FFF", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02", x"F02")
);

process(c0)
variable rel_x : natural;
variable rel_y : natural;
variable lx : natural;
variable ly : natural;
variable pixWrite: std_logic_vector(11 downto 0);
begin
	if rising_edge(c0) then
		if KEY(0) = '0' then
			pixels <= (others => '0');
			lines <= (others => '0');
			active_bricks <= (others => (others => '1'));
		else
			-- Increment pixels and lines
			pixels <= pixels + 1;
			if pixels > MAXPIXELS then
				pixels <= "0000000000";
				lines <= lines + 1;
			end if;
			if lines > MAXLINES then
				lines <= "0000000000";
			end if;
			
			-- Black Pixels Outside Window
			VGA_R <= "0000";
			VGA_G <= "0000";
			VGA_B <= "0000";
		
			-- Inside Valid Window
			if pixels > H_SYNC and lines > V_SYNC then
				-- Place sprite
				if (pixels > H_SYNC) and (pixels <= H_SYNC + (COLS * 16)) and
				(lines > V_SYNC) and (lines <= V_SYNC + (ROWS * 8)) then
					-- Distance from top left corner pixel
					rel_x := to_integer(pixels) - (H_SYNC + 1);
					rel_y := to_integer(lines) - (V_SYNC + 1);
					-- Determine how far into sprite pixels is
					lx := rel_x mod 16;
					ly := rel_y mod 8;
					pixWrite := BRICK(ly, lx);
					-- Determine which column and row the brick is on
					lx := rel_x / 16;
					ly := rel_y / 8;
					if (active_bricks(ly, lx) = '1') then -- Is brick unbroken?
						-- Draw brick
						VGA_R <= pixWrite(11 downto 8);
						VGA_G <= pixWrite(7 downto 4);
						VGA_B <= pixWrite(3 downto 0);
					end if;
				end if;
			end if;
		end if;
	end if;

end process;