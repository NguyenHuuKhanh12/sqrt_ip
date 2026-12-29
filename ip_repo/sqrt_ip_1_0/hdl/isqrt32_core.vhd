library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity isqrt32_core is
    Port (
        clk       : in  STD_LOGIC;
        rst       : in  STD_LOGIC;
        start     : in  STD_LOGIC;
        din       : in  STD_LOGIC_VECTOR(31 downto 0);
        busy      : out STD_LOGIC;
        done      : out STD_LOGIC;
        root      : out STD_LOGIC_VECTOR(15 downto 0);
        remainder : out STD_LOGIC_VECTOR(16 downto 0)
    );
end isqrt32_core;

architecture Behavioral of isqrt32_core is

    signal x : unsigned(31 downto 0);
    signal q : unsigned(15 downto 0);
    signal r : unsigned(16 downto 0);

    signal cnt : unsigned(3 downto 0);
    signal busy_r : STD_LOGIC;

    signal r_sh  : unsigned(18 downto 0);
    signal trial : unsigned(18 downto 0);
    signal diff  : unsigned(18 downto 0);

    signal ge : STD_LOGIC;

    signal q_next : unsigned(15 downto 0);
    signal r_next : unsigned(16 downto 0);

begin

    busy <= busy_r;

    r_sh <= r & x(31 downto 30);

    trial <= '0' & q & "01";

    ge <= '1' when r_sh >= trial else '0';

    diff <= r_sh - trial;

    q_next <= q(14 downto 0) & ge;

    r_next <= diff(16 downto 0) when ge = '1'
              else r_sh(16 downto 0);

    process(clk)
    begin
        if rising_edge(clk) then

            if rst = '1' then

                x         <= (others => '0');
                q         <= (others => '0');
                r         <= (others => '0');
                cnt       <= (others => '0');
                busy_r    <= '0';
                done      <= '0';
                root      <= (others => '0');
                remainder <= (others => '0');

            else

                done <= '0';

                if start = '1' and busy_r = '0' then

                    x      <= unsigned(din);
                    q      <= (others => '0');
                    r      <= (others => '0');
                    cnt    <= (others => '0');
                    busy_r <= '1';

                elsif busy_r = '1' then

                    x   <= x(29 downto 0) & "00";
                    q   <= q_next;
                    r   <= r_next;
                    cnt <= cnt + 1;

                    if cnt = 15 then

                        busy_r <= '0';
                        done   <= '1';

                        root <= STD_LOGIC_VECTOR(q_next);

                        remainder <=
                            STD_LOGIC_VECTOR(r_next);

                    end if;

                end if;

            end if;

        end if;
    end process;

end Behavioral;