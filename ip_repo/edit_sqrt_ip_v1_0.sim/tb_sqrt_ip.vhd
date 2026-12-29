
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_sqrt_ip is
end tb_sqrt_ip;

architecture Behavioral of tb_sqrt_ip is

    constant CLK_PERIOD : time := 10 ns;

    -- Main signals for waveform
    signal clk       : std_logic := '0';
    signal resetn    : std_logic := '0';

    signal din       : std_logic_vector(31 downto 0)
                       := (others => '0');

    signal start     : std_logic := '0';
    signal busy      : std_logic := '0';
    signal done      : std_logic := '0';

    signal root      : std_logic_vector(15 downto 0)
                       := (others => '0');

    signal remainder : std_logic_vector(16 downto 0)
                       := (others => '0');

    signal test_pass : std_logic := '0';

begin

    -- Clock 100 MHz
    clk <= not clk after CLK_PERIOD / 2;

    ------------------------------------------------
    -- AXI interface block
    ------------------------------------------------

    AXI_BLOCK : block

        signal awaddr  : std_logic_vector(4 downto 0)
                         := (others => '0');

        signal awvalid : std_logic := '0';
        signal awready : std_logic;

        signal wdata   : std_logic_vector(31 downto 0)
                         := (others => '0');

        signal wvalid  : std_logic := '0';
        signal wready  : std_logic;

        signal bvalid  : std_logic;
        signal bready  : std_logic := '0';
        signal bresp   : std_logic_vector(1 downto 0);

        signal araddr  : std_logic_vector(4 downto 0)
                         := (others => '0');

        signal arvalid : std_logic := '0';
        signal arready : std_logic;

        signal rdata   : std_logic_vector(31 downto 0);

        signal rvalid  : std_logic;
        signal rready  : std_logic := '0';
        signal rresp   : std_logic_vector(1 downto 0);

    begin

        --------------------------------------------
        -- Device Under Test
        --------------------------------------------

        DUT : entity work.sqrt_ip
            port map (
                s00_axi_aclk    => clk,
                s00_axi_aresetn => resetn,

                s00_axi_awaddr  => awaddr,
                s00_axi_awprot  => "000",
                s00_axi_awvalid => awvalid,
                s00_axi_awready => awready,

                s00_axi_wdata   => wdata,
                s00_axi_wstrb   => "1111",
                s00_axi_wvalid  => wvalid,
                s00_axi_wready  => wready,

                s00_axi_bresp   => bresp,
                s00_axi_bvalid  => bvalid,
                s00_axi_bready  => bready,

                s00_axi_araddr  => araddr,
                s00_axi_arprot  => "000",
                s00_axi_arvalid => arvalid,
                s00_axi_arready => arready,

                s00_axi_rdata   => rdata,
                s00_axi_rresp   => rresp,
                s00_axi_rvalid  => rvalid,
                s00_axi_rready  => rready
            );

        --------------------------------------------
        -- Test process
        --------------------------------------------

        stimulus : process

            -- AXI write
            procedure axi_write (
                addr : natural;
                data : std_logic_vector(31 downto 0)
            ) is

                variable addr_ok : boolean := false;
                variable data_ok : boolean := false;

            begin

                wait until falling_edge(clk);

                awaddr <= std_logic_vector(
                    to_unsigned(addr, 5));

                wdata   <= data;
                awvalid <= '1';
                wvalid  <= '1';

                -- Wait for address and data
                while not (addr_ok and data_ok) loop

                    wait until rising_edge(clk);

                    if awvalid = '1'
                       and awready = '1' then

                        awvalid <= '0';
                        addr_ok := true;

                    end if;

                    if wvalid = '1'
                       and wready = '1' then

                        wvalid <= '0';
                        data_ok := true;

                    end if;

                end loop;

                -- Write response
                bready <= '1';

                wait until rising_edge(clk)
                    and bvalid = '1';

                assert bresp = "00"
                    report "AXI WRITE ERROR"
                    severity failure;

                bready <= '0';

            end procedure;

            ----------------------------------------
            -- AXI read
            ----------------------------------------

            procedure axi_read (
                addr : natural;
                variable data :
                    out std_logic_vector(31 downto 0)
            ) is

            begin

                wait until falling_edge(clk);

                araddr <= std_logic_vector(
                    to_unsigned(addr, 5));

                arvalid <= '1';

                wait until rising_edge(clk)
                    and arready = '1';

                arvalid <= '0';
                rready  <= '1';

                wait until rising_edge(clk)
                    and rvalid = '1';

                data := rdata;

                assert rresp = "00"
                    report "AXI READ ERROR"
                    severity failure;

                rready <= '0';

            end procedure;

            ----------------------------------------
            -- Test square root
            ----------------------------------------

            procedure test_sqrt (
                number_in : std_logic_vector(31 downto 0);
                expected_root : natural;
                expected_rem  : natural
            ) is

                variable status_data :
                    std_logic_vector(31 downto 0);

                variable root_data :
                    std_logic_vector(31 downto 0);

                variable rem_data :
                    std_logic_vector(31 downto 0);

                variable completed : boolean := false;

            begin

                din       <= number_in;
                test_pass <= '0';
                done      <= '0';
                busy      <= '0';

                -- Clear DONE
                axi_write(16#04#, x"00000002");

                -- Write input number
                axi_write(16#08#, number_in);

                -- Start calculation
                start <= '1';

                axi_write(16#00#, x"00000001");

                start <= '0';

                -- Read BUSY and DONE
                for i in 0 to 100 loop

                    axi_read(16#04#, status_data);

                    busy <= status_data(0);
                    done <= status_data(1);

                    if status_data(1) = '1' then
                        completed := true;
                        exit;
                    end if;

                end loop;

                assert completed
                    report "DONE TIMEOUT"
                    severity failure;

                -- Read square root
                axi_read(16#0C#, root_data);

                root <= root_data(15 downto 0);

                -- Read remainder
                axi_read(16#10#, rem_data);

                remainder <= rem_data(16 downto 0);

                -- Check results
                assert unsigned(root_data) = expected_root
                    report "WRONG ROOT"
                    severity failure;

                assert unsigned(rem_data) = expected_rem
                    report "WRONG REMAINDER"
                    severity failure;

                test_pass <= '1';

                report "TEST PASSED"
                    severity note;

                wait for 200 ns;

            end procedure;

        begin

            ----------------------------------------
            -- Reset
            ----------------------------------------

            resetn <= '0';
            wait for 100 ns;

            resetn <= '1';
            wait for 50 ns;

            ----------------------------------------
            -- Test 1: sqrt(9) = 3
            ----------------------------------------

            test_sqrt(x"00000009", 3, 0);

            ----------------------------------------
            -- Test 2: sqrt(15) = 3, remainder = 6
            ----------------------------------------

            test_sqrt(x"0000000F", 3, 6);

            ----------------------------------------
            -- Test 3: sqrt(100) = 10
            ----------------------------------------

            test_sqrt(x"00000064", 10, 0);

            ----------------------------------------
            -- Test 4: sqrt(200) = 14, remainder = 4
            ----------------------------------------

            test_sqrt(x"000000C8", 14, 4);

            ----------------------------------------
            -- Test 5: sqrt(65536) = 256
            ----------------------------------------

            test_sqrt(x"00010000", 256, 0);

            ----------------------------------------
            -- Test 6: Maximum 32-bit number
            ----------------------------------------

            test_sqrt(x"FFFFFFFF", 65535, 131070);

            report "ALL TESTS PASSED"
                severity note;

            std.env.stop;

            wait;

        end process;

    end block AXI_BLOCK;

    -- Stop simulation if AXI hangs
    watchdog : process
    begin
        wait for 100 us;

        assert false
            report "SIMULATION TIMEOUT"
            severity failure;

        wait;
    end process;

end Behavioral;
