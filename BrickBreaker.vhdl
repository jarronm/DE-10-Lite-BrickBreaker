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
		VGA_VS : out std_logic;
		
		
		
		HEX0	: out std_logic_vector(7 downto 0);
		HEX1	: out std_logic_vector(7 downto 0);
		HEX2	: out std_logic_vector(7 downto 0);
		HEX3	: out std_logic_vector(7 downto 0);
		HEX4	: out std_logic_vector(7 downto 0);
		HEX5	: out std_logic_vector(7 downto 0);
		
		
		AUDIO_OUT : out std_logic

		
		
	);
end entity BrickBreaker;

architecture Blake of BrickBreaker is

type SEG_LIB is array (0 to 16) of std_logic_vector (7 downto 0);
constant seg_table : SEG_LIB := (
		not X"3F", not X"06", not X"5B", not X"4F", 
		not X"66", not X"6D", not X"7D", not X"07", 
		not X"7F", not X"6F", not X"77", not X"7C", 
		not X"39", not X"5E", not X"79", not X"71",
		not X"38"
	);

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
	
	component my_PLL
		PORT
	(
		areset		: IN STD_LOGIC  := '0';
		inclk0		: IN STD_LOGIC  := '0';
		c0		: OUT STD_LOGIC ;
		c1		: OUT STD_LOGIC ;
		locked		: OUT STD_LOGIC 
	);
	end component my_PLL;
	signal ca0	: std_logic;
	signal ca1	: STD_LOGIC;
	signal inclka	: std_logic;
	
	component ADCWizard
		PORT(
			adc_pll_clock_clk      : in  std_logic                     := '0';             --  adc_pll_clock.clk
			adc_pll_locked_export  : in  std_logic                     := '0';             -- adc_pll_locked.export
			clock_clk              : in  std_logic                     := '0';             --          clock.clk
			command_valid          : in  std_logic                     := '0';             --        command.valid
			command_channel        : in  std_logic_vector(4 downto 0)  := (others => '0'); --               .channel
			command_startofpacket  : in  std_logic                     := '0';             --               .startofpacket
			command_endofpacket    : in  std_logic                     := '0';             --               .endofpacket
			command_ready          : out std_logic;                                        --               .ready
			reset_sink_reset_n     : in  std_logic                     := '0';             --     reset_sink.reset_n
			response_valid         : out std_logic;                                        --       response.valid
			response_channel       : out std_logic_vector(4 downto 0);                     --               .channel
			response_data          : out std_logic_vector(11 downto 0);                    --               .data
			response_startofpacket : out std_logic;                                        --               .startofpacket
			response_endofpacket   : out std_logic   
		);
	end component ADCWizard;
	signal adclocked						: std_logic;
	signal command_valid					: std_logic := '0';
	signal command_channel       		: std_logic_vector(4 downto 0) := "00001";
	signal command_startofpacket 		: std_logic := '1';
	signal command_endofpacket   		: std_logic := '1';
	signal command_ready					: std_logic;
	signal reset_sink_reset_n    		: std_logic := '1';
	signal response_valid        		: std_logic;
	signal response_channel      		: std_logic_vector(4 downto 0);
	signal response_data         		: std_logic_vector(11 downto 0);
	signal response_startofpacket		: std_logic;
	signal response_endofpacket  		: std_logic;
	
	type command_type is (IDLE, READING);
	signal adc_state	: command_type := IDLE;

	type ball_direction is (IDLE, DOWN, UP, UL, UR, DL, DR);
	signal ball_state : ball_direction := IDLE;
	
	type audio_noise is (IDLE, BOUNCE, BREAK, WALL, LOSE);
	signal audio_sel : audio_noise := IDLE;
	signal audio_count : integer range 0 to 5000000 := 0;
	signal audio : std_logic := '0';
	
	signal balls_rem : unsigned(3 downto 0) := "0101";

	signal data			: std_logic_vector(11 downto 0);
	signal slowerdown : integer := 0;
	signal paddlePos  : unsigned(11 downto 0);
	signal ballX 		: unsigned(11 downto 0) := to_unsigned(320, 12);
	signal ballY		: unsigned(11 downto 0) := to_unsigned(250, 12);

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
	
	type paddleSprite is array(0 to 4, 0 to 19) of std_logic_vector(11 downto 0);
	
	constant PADDLE : paddleSprite := (
		(x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841"),
		(x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841"),
		(x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841"),
		(x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841"),
		(x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841", x"841")
	);
	
	type ballSprite is array(0 to 9, 0 to 9) of std_logic_vector(11 downto 0);
	
	constant BALL : ballSprite := (
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF"),
		(x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF", x"FFF")
	);
	
begin
--processes here
inclk0 <= MAX10_CLK1_50;
inclka <= ADC_CLK_10;

	PLL1 : PLL
	port map(
		areset => areset,
		inclk0 => inclk0,
		c0 => c0,
		locked => locked
	);
	
	my_PLL1 : my_PLL
	port map(
		areset => areset,
		inclk0 => inclka,
		c0	=> ca0,
		c1	=> ca1,
		locked	=> adclocked
	);
	
	ADCWizard1 : ADCWizard
port map (
	adc_pll_clock_clk 		=> ca1,
	adc_pll_locked_export 	=> adclocked,
	clock_clk					=> ADC_CLK_10,
	command_valid				=> command_valid,
	command_channel			=> command_channel,
	command_startofpacket	=> command_startofpacket,
	command_endofpacket		=> command_endofpacket,
	command_ready				=> command_ready,
	reset_sink_reset_n		=> reset_sink_reset_n,
	response_valid				=> response_valid,
	response_channel			=> response_channel,
	response_data				=> response_data,
	response_startofpacket	=> response_startofpacket,
	response_endofpacket		=> response_endofpacket
);


	process(c0)
	variable rel_x : natural;
	variable rel_y : natural;
	variable lx : natural;
	variable ly : natural;
	variable bxL: natural;
	variable bxR: natural;
	variable pixWrite: std_logic_vector(11 downto 0);
	variable paddle_x: unsigned(11 downto 0);
	variable frameCount : natural := 0;
	begin
		if rising_edge(c0) then
			if KEY(0) = '0' then
				pixels <= (others => '0');
				lines <= (others => '0');
				active_bricks <= (others => (others => '1'));
				ball_state <= IDLE;
				frameCount := 0;
				audio_count <= 0;
				audio_sel <= IDLE;
				audio <= '0';
				balls_rem <= "0101";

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
				
				-- Audio output
				case audio_sel is
					when IDLE =>
						AUDIO_OUT <= '0';
					when BOUNCE =>
						if audio_count >= 5000000 then
							audio_count <= 0;
							audio <= '0';
							audio_sel <= IDLE;

						elsif audio_count < 1000000 then
							if audio_count mod 10000 = 0 then
								audio <= not audio;
							end if;
							audio_count <= audio_count + 1;

						elsif audio_count < 2500000 then
							if audio_count mod 16000 = 0 then
								audio <= not audio;
							end if;
							audio_count <= audio_count + 1;

						elsif audio_count < 3500000 then
							if audio_count mod 24000 = 0 then
								audio <= not audio;
							end if;
							audio_count <= audio_count + 1;

						else
							audio <= '0';
							audio_count <= audio_count + 1;
						end if;
					when BREAK =>
						if audio_count >= 5000000 then
							audio_count <= 0;
							audio <= '0';
							audio_sel <= IDLE;

						elsif audio_count mod (10000 + (audio_count / 500)) = 0 then
							audio <= not audio;
							audio_count <= audio_count + 1;

						else
							audio_count <= audio_count + 1;
						end if;
					when WALL =>
						if audio_count >= 1000000 then
							audio_count <= 0;
							audio <= '0';
							audio_sel <= IDLE;

						elsif audio_count mod 10000 = 0 then
							audio <= not audio;
							audio_count <= audio_count + 1;

						else
							audio_count <= audio_count + 1;
						end if;
					when LOSE =>
						if audio_count = 5000000 then
							audio_count <= 0;
							audio <= '0';
							audio_sel <= IDLE;
						elsif audio_count mod 99999 = 0 then
							audio <= not audio;
							audio_count <= audio_count + 1;
						else
							audio_count <= audio_count + 1;
						end if;
					when others=>
						audio_sel <= IDLE;
				end case;
				AUDIO_OUT <= audio;
				
				-- Ball movement
					if (lines = V_SYNC and pixels = H_SYNC) then
						if frameCount = 1 then
							case ball_state is
								when IDLE =>
									ballY <= to_unsigned(250, 12);
									ballX <= to_unsigned(320, 12);
									if KEY(1) = '0' then
										if (balls_rem > 0) then
											ball_state <= DOWN;
										end if;
									end if;
								-- Downward
								when DOWN =>
									ballY <= ballY + 7;
									-- paddle collision
									if ((ballY + 5) >= 470 and (ballY + 5) < 475) then -- top of paddle 
										if ballX < (paddlePos - 10) and ballX >= (paddlePos - 24) then
											ball_state <= UL;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										elsif ballX < (paddlePos + 10) and ballX >= (paddlePos - 10) then
											ball_state <= UP;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										elsif ballX < (paddlePos + 24) and ballX >= (paddlePos + 10) then
											ball_state <= UR;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										end if;
									end if;
									-- brick collision
									ly := to_integer(ballY + 5) / 8;
									
									if (ly mod 2) = 1 then
										bxR := to_integer(ballX + 5 + 8) / 16;
										bxL := to_integer(ballX - 4 + 8) / 16;
									else
										bxR := to_integer(ballX + 5) / 16;
										bxL := to_integer(ballX - 4) / 16;
									end if;
									
									if (ly < 30 and (active_bricks(ly, bxR) = '1' or active_bricks(ly, bxL) = '1')) then
										if (active_bricks(ly, bxR) = '1') then
											active_bricks(ly, bxR) <= '0';
										end if;
										if (active_bricks(ly, bxL) = '1') then
											active_bricks(ly, bxL) <= '0';
										end if;
										audio_count <= 0;
										audio_sel <= BREAK;
										ball_state <= UP;
									end if;
									
									-- Insert U suck bro logic here
									if (ballY + V_SYNC - 5) >= MAXLINES then
										ball_state <= IDLE;
										audio_count <= 0;
										audio_sel <= LOSE;
										balls_rem <= balls_rem - 1;
									end if;
									
								when DL =>
									ballY <= ballY + 7;
									ballX <= ballX - 7;
									-- paddle collision
									if ((ballY + 5) >= 470 and (ballY + 5) < 475) then -- top of paddle 
										if ballX < (paddlePos - 10) and ballX >= (paddlePos - 24) then
											ball_state <= UL;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										elsif ballX < (paddlePos + 10) and ballX >= (paddlePos - 10) then
											ball_state <= UP;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										elsif ballX < (paddlePos + 24) and ballX >= (paddlePos + 10) then
											ball_state <= UR;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										end if;
									end if;
									-- brick collision
									ly := to_integer(ballY + 5) / 8;
									
									if (ly mod 2) = 1 then
										bxR := to_integer(ballX + 5 + 8) / 16;
										bxL := to_integer(ballX - 4 + 8) / 16;
									else
										bxR := to_integer(ballX + 5) / 16;
										bxL := to_integer(ballX - 4) / 16;
									end if;
									
									if (ly < 30 and (active_bricks(ly, bxR) = '1' or active_bricks(ly, bxL) = '1')) then
										if (active_bricks(ly, bxR) = '1') then
											active_bricks(ly, bxR) <= '0';
										end if;
										if (active_bricks(ly, bxL) = '1') then
											active_bricks(ly, bxL) <= '0';
										end if;
										audio_count <= 0;
										audio_sel <= BREAK;
										ball_state <= UL;
									end if;
									
									-- left wall collision
									if ((ballX + H_SYNC - 5) <= H_SYNC) then
										ball_state <= DR;
										audio_count <= 0;
										audio_sel <= WALL;
									end if;
									
									if (ballY + V_SYNC - 5) >= MAXLINES then
										ball_state <= IDLE;
										audio_count <= 0;
										audio_sel <= LOSE;
										balls_rem <= balls_rem - 1;
									end if;
									
								when DR =>
									ballY <= ballY + 7;
									ballX <= ballX + 7;
									-- paddle collision
									if ((ballY + 5) >= 470 and (ballY + 5) < 475) then -- top of paddle 
										if ballX < (paddlePos - 10) and ballX >= (paddlePos - 24) then
											ball_state <= UL;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										elsif ballX < (paddlePos + 10) and ballX >= (paddlePos - 10) then
											ball_state <= UP;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										elsif ballX < (paddlePos + 24) and ballX >= (paddlePos + 10) then
											ball_state <= UR;
											audio_count <= 0;
											audio_sel <= BOUNCE;
										end if;
									end if;
									-- brick collision
									ly := to_integer(ballY + 5) / 8;
									
									if (ly mod 2) = 1 then
										bxR := to_integer(ballX + 5 + 8) / 16;
										bxL := to_integer(ballX - 4 + 8) / 16;
									else
										bxR := to_integer(ballX + 5) / 16;
										bxL := to_integer(ballX - 4) / 16;
									end if;
									
									if (ly < 30 and (active_bricks(ly, bxR) = '1' or active_bricks(ly, bxL) = '1')) then
										if (active_bricks(ly, bxR) = '1') then
											active_bricks(ly, bxR) <= '0';
										end if;
										if (active_bricks(ly, bxL) = '1') then
											active_bricks(ly, bxL) <= '0';
										end if;
										audio_count <= 0;
										audio_sel <= BREAK;
										ball_state <= UR;
									end if;
									
									-- right wall collision
									if ((ballX + H_SYNC + 5) >= MAXPIXELS) then
										ball_state <= DL;
										audio_count <= 0;
										audio_sel <= WALL;
									end if;
									
									if (ballY + V_SYNC - 5) >= MAXLINES then
										ball_state <= IDLE;
										audio_count <= 0;
										audio_sel <= LOSE;
										balls_rem <= balls_rem - 1;
									end if;
									
								-- Upward
								when UP =>
									ballY <= ballY - 7;
									-- top wall collision
									if ((ballY + V_SYNC - 5) <= V_SYNC) then
										ball_state <= DOWN;
										audio_count <= 0;
										audio_sel <= WALL;
									end if;
									-- brick collision
									ly := to_integer(ballY - 5) / 8;
									
									if (ly mod 2) = 1 then
										bxR := to_integer(ballX + 5 + 8) / 16;
										bxL := to_integer(ballX - 4 + 8) / 16;
									else
										bxR := to_integer(ballX + 5) / 16;
										bxL := to_integer(ballX - 4) / 16;
									end if;
									
									if (ly < 30 and (active_bricks(ly, bxR) = '1' or active_bricks(ly, bxL) = '1')) then
										if (active_bricks(ly, bxR) = '1') then
											active_bricks(ly, bxR) <= '0';
										end if;
										if (active_bricks(ly, bxL) = '1') then
											active_bricks(ly, bxL) <= '0';
										end if;
										audio_count <= 0;
										audio_sel <= BREAK;
										ball_state <= DOWN;
									end if;
									
									
								when UL =>
									ballY <= ballY - 7;
									ballX <= ballX - 7;
									-- left wall collision
									if ((ballX + H_SYNC - 5) <= H_SYNC) then
										ball_state <= UR;
										audio_count <= 0;
										audio_sel <= WALL;
									end if;
									-- top wall collision
									if ((ballY + V_SYNC - 5) <= V_SYNC) then
										ball_state <= DL;
										audio_count <= 0;
										audio_sel <= WALL;
									end if;
									-- brick collision
									ly := to_integer(ballY - 5) / 8;
									
									if (ly mod 2) = 1 then
										bxR := to_integer(ballX + 5 + 8) / 16;
										bxL := to_integer(ballX - 4 + 8) / 16;
									else
										bxR := to_integer(ballX + 5) / 16;
										bxL := to_integer(ballX - 4) / 16;
									end if;
									
									if (ly < 30 and (active_bricks(ly, bxR) = '1' or active_bricks(ly, bxL) = '1')) then
										if (active_bricks(ly, bxR) = '1') then
											active_bricks(ly, bxR) <= '0';
										end if;
										if (active_bricks(ly, bxL) = '1') then
											active_bricks(ly, bxL) <= '0';
										end if;
										ball_state <= DL;
										audio_count <= 0;
										audio_sel <= BREAK;
									end if;
									
									
								when UR =>
									ballY <= ballY - 7;
									ballX <= ballX + 7;
									-- right wall collision
									if ((ballX + H_SYNC + 5) >= MAXPIXELS) then
										ball_state <= UL;
										audio_count <= 0;
										audio_sel <= WALL;
									end if;
									-- top wall collision
									if ((ballY + V_SYNC - 5) <= V_SYNC) then
										ball_state <= DR;
										audio_count <= 0;
										audio_sel <= WALL;
									end if;
									-- brick collision
									ly := to_integer(ballY - 5) / 8;
									
									if (ly mod 2) = 1 then
										bxR := to_integer(ballX + 5 + 8) / 16;
										bxL := to_integer(ballX - 4 + 8) / 16;
									else
										bxR := to_integer(ballX + 5) / 16;
										bxL := to_integer(ballX - 4) / 16;
									end if;
									
									if (ly < 30 and (active_bricks(ly, bxR) = '1' or active_bricks(ly, bxL) = '1')) then
										if (active_bricks(ly, bxR) = '1') then
											active_bricks(ly, bxR) <= '0';
										end if;
										if (active_bricks(ly, bxL) = '1') then
											active_bricks(ly, bxL) <= '0';
										end if;
										ball_state <= DR;
										audio_count <= 0;
										audio_sel <= BREAK;
									end if;
									
									
								when others =>
									audio_count <= 0;
									ball_state <= IDLE;
									audio_sel <= IDLE;
							end case;
							frameCount := 0;
						else
							frameCount := frameCount + 1;
						end if;
					end if;
				
				-- Black Pixels Outside Window
				VGA_R <= "0000";
				VGA_G <= "0000";
				VGA_B <= "0000";
			
				-- Inside Valid Window
				if pixels > H_SYNC and lines > V_SYNC then
					
					------------------Place brick sprites--------------------
					if (pixels > H_SYNC) and (pixels <= H_SYNC + (COLS * 16)) and
					(lines > V_SYNC) and (lines <= V_SYNC + (ROWS * 8)) then
						-- Distance from top left corner pixel
						rel_x := to_integer(pixels - (H_SYNC + 1));
						rel_y := to_integer(lines - (V_SYNC + 1));
						-- Apply offset to odd rows
						if ((rel_y / 8) mod 2) = 1 then
							rel_x := rel_x + 8;
						end if;
						-- Determine which column and row the brick is on
						lx := rel_x / 16;
						ly := rel_y / 8;
						
						if (active_bricks(ly, lx) = '1') then -- Is brick unbroken?
							-- How far into sprite
							lx := rel_x mod 16;
							ly := rel_y mod 8;
							pixWrite := BRICK(ly, lx);
							-- Draw brick
							VGA_R <= pixWrite(11 downto 8);
							VGA_G <= pixWrite(7 downto 4);
							VGA_B <= pixWrite(3 downto 0);
						end if;
					end if;
					-----------------Paddle Logic---------------------------
					paddle_x := unsigned(data) / 6;

					if paddle_x > 620 then
						paddle_x := to_unsigned(620, 12);
					end if;

					if paddle_x < 20 then
						paddle_x := to_unsigned(20, 12);
					end if;
					paddlePos <= paddle_x;
					
					if (pixels > H_SYNC + (paddlePos - 20)) and (pixels <= H_SYNC + (paddlePos + 20)) and
					(lines > V_SYNC + 470) and (lines <= V_SYNC + 475) then
						-- Distance from top left corner pixel
						rel_x := to_integer(pixels - (H_SYNC + 1));
						rel_y := to_integer(lines - (V_SYNC + 1));
						lx := rel_x mod 20;
						ly := rel_y mod 5;
						pixWrite := PADDLE(ly, lx);
						-- Draw paddle
						VGA_R <= pixWrite(11 downto 8);
						VGA_G <= pixWrite(7 downto 4);
						VGA_B <= pixWrite(3 downto 0);
					end if;
					
					---------------Ball Drawing---------------------
					
					if (pixels > H_SYNC + ballX - 4) and (pixels <= H_SYNC + ballX + 5) and
					(lines > V_SYNC + ballY - 4) and (lines <= V_SYNC + ballY + 5) then
						-- Distance from top left corner pixel
						rel_x := to_integer(pixels - (H_SYNC + 1));
						rel_y := to_integer(lines - (V_SYNC + 1));
						lx := (rel_x mod 10);
						ly := rel_y mod 10;
						pixWrite := BALL(ly, lx);
						-- Draw ball
						if (balls_rem > 0) then
							VGA_R <= pixWrite(11 downto 8);
							VGA_G <= pixWrite(7 downto 4);
							VGA_B <= pixWrite(3 downto 0);
						end if;
					end if;
					
					----------------Debugging-----------------------
					--if (pixels = H_SYNC + ballX + 6 or pixels = H_SYNC + ballX - 4) then
					--	VGA_R <= "0000";
					--	VGA_G <= "0000";
					--	VGA_B <= "1001";
					--end if;
					
					
				end if;
			end if;
		end if;

	end process;


	
	process(ca0)
	begin
		if rising_edge(ca0) then
			if KEY(0) = '0'  or adclocked = '0' then
				reset_sink_reset_n <= '0';
				adc_state <= IDLE;
				command_valid <= '0';
				slowerdown <= 0;
				data <= (others => '0');
			else
			--------------ADC Logic--------------------
			reset_sink_reset_n <= '1';
				case adc_state is
					when IDLE =>
						if slowerdown >= 100000 then
							command_valid <= '1';
						else
							slowerdown <= slowerdown + 1;
						end if;
						if command_ready = '1' and command_valid = '1' then
							command_valid <= '0';
							slowerdown <= 0;
							adc_state <= READING;
						end if;
		
					when READING =>
						if response_valid = '1' then
							data <= response_data;
							adc_state <= IDLE;
						end if;
					
					when others =>
						adc_state <= IDLE;
				
				end case;
				----------------------------------------------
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

	
	
	HEX0 <= seg_table(to_integer(unsigned(balls_rem)));
	HEX1 <= X"FF";
	HEX2 <= seg_table(16);
	HEX3 <= seg_table(16);
	HEX4 <= seg_table(10);
	HEX5 <= seg_table(11);
	

	
end architecture Blake;
