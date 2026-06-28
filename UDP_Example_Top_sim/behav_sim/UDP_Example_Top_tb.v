// Verilog testbench created by TD v6.2.168116
// 2026-06-28 13:32:05

`timescale 1ns / 1ps

module UDP_Example_Top_tb();

reg clk_50;
reg key1;
reg phy1_rgmii_rx_clk;
reg phy1_rgmii_rx_ctl;
reg [3:0] phy1_rgmii_rx_data;
reg sd_miso;
wire HDMI_CLK_P;
wire HDMI_D0_P;
wire HDMI_D1_P;
wire HDMI_D2_P;
wire [15:0] dled;
wire [3:0] led_data;
wire phy1_rgmii_tx_clk;
wire phy1_rgmii_tx_ctl;
wire [3:0] phy1_rgmii_tx_data;
wire sd_clk;
wire sd_cs;
wire sd_mosi;

//Clock process
parameter PERIOD = 10;
always #(PERIOD/2) sd_clk = ~sd_clk;

glbl glbl();

//Unit Instantiate
UDP_Example_Top u_dut(
	.clk_50(clk_50),
	.key1(key1),
	.phy1_rgmii_rx_clk(phy1_rgmii_rx_clk),
	.phy1_rgmii_rx_ctl(phy1_rgmii_rx_ctl),
	.phy1_rgmii_rx_data(phy1_rgmii_rx_data),
	.sd_miso(sd_miso),
	.HDMI_CLK_P(HDMI_CLK_P),
	.HDMI_D0_P(HDMI_D0_P),
	.HDMI_D1_P(HDMI_D1_P),
	.HDMI_D2_P(HDMI_D2_P),
	.dled(dled),
	.led_data(led_data),
	.phy1_rgmii_tx_clk(phy1_rgmii_tx_clk),
	.phy1_rgmii_tx_ctl(phy1_rgmii_tx_ctl),
	.phy1_rgmii_tx_data(phy1_rgmii_tx_data),
	.sd_clk(sd_clk),
	.sd_cs(sd_cs),
	.sd_mosi(sd_mosi)
);

//Stimulus process
initial begin
//To be inserted
end

endmodule