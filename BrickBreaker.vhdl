library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity BrickBreaker is
	port(
		ADC_CLK_10 : in std_logic;
		MAX10_CLK1_50 : in std_logic;
		MAX10_CLK2_50 : in std_logic;
		KEY : in std_logic_vector(1 downto 0);

		VGA_B : out std_logic_vector(3 downto 0);
		VGA_G : out std_logic_vector(3 downto 0);
		VGA_R : out std_logic_vector(3 downto 0);
		VGA_HS : out std_logic;
		VGA_VS : out std_logic
	);
end entity BrickBreaker;

architecture Blake of BrickBreaker is

	component PLL 
		PORT(
			areset		: IN STD_LOGIC  ;
			inclk0		: IN STD_LOGIC  ;
			c0				: OUT STD_LOGIC ;
			locked		: OUT STD_LOGIC 
		);
	end component PLL;
	
	signal areset	: std_logic:= '0';
	signal inclk0	: std_logic;
	signal c0		: std_logic;
	signal locked	: std_logic;


	signal lines	: unsigned (9 downto 0):= "0000000000";
	signal pixels	: unsigned (9 downto 0):= "0000000000";
	
	constant HFP	: unsigned (9 downto 0):= "0000010000"; --16
	constant HSP	: unsigned (9 downto 0):= "0001100000"; --96
	constant HBP	: unsigned (9 downto 0):= "0000110000"; --48
	constant HPD	: unsigned (9 downto 0):= "1010000000"; --640
	
	constant VFP	: unsigned (9 downto 0):= "0000001010"; --10
	constant VSP	: unsigned (9 downto 0):= "0000000010"; --2
	constant VBP	: unsigned (9 downto 0):= "0000100001"; --33
	constant VPD	: unsigned (9 downto 0):= "0111100000"; --480
	
	constant MAXLINES	: unsigned (9 downto 0):= "1000001101"; --525
	constant MAXPIXELS	: unsigned (9 downto 0):= "1100100000"; --800
	
	constant H_SYNC : unsigned (9 downto 0) := HFP + HSP + HBP;
	constant V_SYNC : unsigned (9 downto 0) := VFP + VSP + VBP;
	
	signal brickX : unsigned (9 downto 0) := "0000000000";
	signal brickY : unsigned (9 downto 0) := "0000000000";
	
	variable xOffset : integer;
	variable xPos    : integer;
	variable yPos    : integer;
	
begin
--processes here
inclk0 <= MAX10_CLK1_50;

	PLL1 : PLL
	port map(
		areset => areset,
		inclk0 => inclk0,
		c0 => c0,
		locked => locked
	);
	
	process(c0)
	begin
		if rising_edge(c0) then
			if KEY(0) = '0' then
				pixels <= (others => '0');
				lines <= (others => '0');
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
					brickX <= (to_integer(unsigned(pixels)) - H_SYNC) mod 16;
					brickY <= (to_integer(unsigned(lines)) - V_SYNC) mod 8;
						-- Draw brick
					if brickX < 15 and brickY < 7 then
						VGA_R <= "1110";
						VGA_G <= "0000";
						VGA_B <= "0010";
					end if;
					
					xOffset := 0;

					yPos := to_integer(unsigned(lines)) - V_SYNC;

					if (yPos / 9) mod 2 = 1 then
						xOffset := 8;
					end if;

					xPos := (to_integer(unsigned(pixels)) - H_SYNC + xOffset) mod 17;

					if xPos < 16 and (yPos mod 9) < 8 then
						VGA_R <= "1110";
						VGA_G <= "0000";
						VGA_B <= "0010";
					end if;
					
					
					if xPos = 16 or (yPos mod 9) = 8 then
						VGA_R <= "1111";
						VGA_G <= "1111";
						VGA_B <= "1111";
					elsif xPos < 16 and (yPos mod 9) < 8 then
						VGA_R <= "1110";
						VGA_G <= "0000";
						VGA_B <= "0010";
					end if;
						
				end if;
			end if;
		end if;
	end process;


	
	process(pixels)
	begin
		-- Horizontal Updates
		if (pixels > HFP and pixels < HFP + HSP) then
			VGA_HS <= '0';
		else
			VGA_HS <= '1';
		end if;
			
	end process;
	
	process(lines)
	begin
		-- Vertical Updates
		if lines > VFP and lines < VFP + VSP then
			VGA_VS <= '0';
		else
			VGA_VS <= '1';
		end if;
		if lines > VFP + VSP + VBP then
			--line data
		end if;
	end process;	

	
end architecture Blake;