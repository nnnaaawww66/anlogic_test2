#
cd D:/Anlogic/Project/anlogic_test2/UDP_Example_Top_sim/behav_sim
#
#
# Create work library
#
vlib work
#
# compiled simulation library
#
#
# sim_release file path
#
vlog D:/Anlogic/TD_6.2.1_Engineer/sim_release/common/*.*v
vlog D:/Anlogic/TD_6.2.1_Engineer/sim_release/common/apm/*.*v
vlog D:/Anlogic/TD_6.2.1_Engineer/sim_release/eg4/*.*v
#
# Compile sources
#
vlog  -work work ../../src/UDP_Example_Top.v
vlog  -work work ../../al_ip/pll_50.v
vlog  -work work ../../src/sd/sd_ctrl_top.v
vlog  -work work ../../src/sd/sd_init.v
vlog  -work work ../../src/sd/sd_read.v
vlog  -work work ../../src/sd/sd_read_photo.v
vlog  -work work ../../src/sdr/rtl/sdram_top.v
vlog  -work work ../../al_ip/clk_pll.v
vlog  -work work ../../src/sdr/rtl/app_wrrd.v
vlog  -work work ../../al_ip/fifo_sdr_data_2.v
vlog  -work work ../../src/sdr/rtl/enc_file/sdr_as_ram.enc.v
vlog  -work work ../../src/sdr/rtl/enc_file/sdr_init_ref.enc.v
vlog  -work work ../../src/sdr/rtl/enc_file/sdr_wrrd.enc.v
vlog  -work work ../../src/clk_gen_rst_gen.v
vlog  -work work ../../src/div_clk_gen.v
vlog  -work work ../../al_ip/pll_gen.v
vlog  -work work ../../al_ip/clk_wize.v
vlog  -work work ../../src/app/app.v
vlog  -work work ../../src/app/addr_crt.v
vlog  -work work ../../al_ip/ram.v
vlog  -work work ../../src/hdmi_rtl/vga_disp_rtl.v
vlog  -work work ../../src/hdmi_rtl/hdmi_tx.vhd
vlog  -work work ../../src/hdmi_rtl/enc_file/DVITransmitter.enc.vhd
vlog  -work work ../../src/hdmi_rtl/enc_file/TMDSEncoder.enc.vhd
vlog  -work work ../../src/hdmi_rtl/enc_file/SerializerN_1_lvds.enc.vhd
vlog  -work work ../../src/hdmi_rtl/enc_file/SerializerN_1_lvds_dat.enc.vhd
vlog  -work work ../../src/led.v
vlog  -work work ../../src/udp_data_tpg.v
vlog  -work work ../../src/udp_loopback.v
vlog  -work work ../../src/udp_ip_protocol_stack_merge.enc.v
vlog  -work work ../../src/temac_block.v
vlog  -work work ../../src/tx_clk_en_gen.v
vlog  -work work ../../src/rgmii_interface.v
vlog  -work work ../../src/ODDR.v
vlog  -work work ../../src/IDDR.v
vlog  -work work ../../al_ip/TEMAC_CORE/TEMAC_CORE.v
vlog  -work work ../../al_ip/TEMAC_CORE/RTL/mac_core_aead6cd6dadd.v
vlog  -work work ../../al_ip/TEMAC_CORE/RTL/TEMAC_CORE_aead6cd6dadd.v
vlog  -work work ../../src/temac_clk_gen.v
vlog  -work work ../../src/tx_client_fifo.v
vlog  -work work ../../src/RAMB16_S9_S9.v
vlog  -work work ../../src/rx_client_fifo.v
vlog  -work work UDP_Example_Top_tb.v
#
# Call vsim to invoke simulator
#
vsim -t ps -voptargs="+acc" work.UDP_Example_Top_tb work.GLBL
view vave signals
#
# Add waves
#
add wave *
#
# Run simulation
#
run 1us
stop
#
# End