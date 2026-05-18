`timescale 1ns / 1ps
//********************************************************************** 
// -------------------------------------------------------------------
// >>>>>>>>>>>>>>>>>>>>>>>Copyright Notice<<<<<<<<<<<<<<<<<<<<<<<<<<<< 
// ------------------------------------------------------------------- 
//             /\ --------------- 
//            /  \ ------------- 
//           / /\ \ -----------
//          / /  \ \ ---------
//         / /    \ \ ------- 
//        / /      \ \ ----- 
//       / /_ _ _   \ \ --- 
//      /_ _ _ _ _\  \_\ -
//*********************************************************************** 
// Author: suluyang 
// Email:luyang.su@anlogic.com 
// Date:2020/10/26 
// Description: 
// 
// web：www.anlogic.com 
//------------------------------------------------------------------- 
//*********************************************************************/
module udp_loopback(

input   wire		app_rx_clk		   ,
input   wire		app_tx_clk		   ,
input   wire		reset              ,
input   wire [23:0]	app_rx_data        ,
input   wire		app_rx_data_valid  ,
input   wire [15:0] app_rx_data_length ,
			
input   wire		udp_tx_ready       ,
input   wire		app_tx_ack         ,
output  wire  [7:0] app_tx_data        ,
output	reg  		app_tx_data_request,
output	reg  		app_tx_data_valid  ,
output  reg  [15:0]	udp_data_length	   ,
output  full_flag,
output [11:0 ] udp_wrusedw	,
input sd2pc_en
			
);
parameter  			 	DEVICE            = "EG4";//"PH1","EG4"

reg         app_tx_data_read;
wire [11:0] udp_packet_fifo_data_cnt;
reg  [15:0] fifo_read_data_cnt;
reg  [15:0] udp_data_length_reg_ff1;
reg  [15:0] udp_data_length_reg_ff2;
// Cross-clock transfer: write-side captured length and toggle
reg  [15:0] app_rx_len_w;
reg         app_rx_data_valid_d;
reg         len_toggle_w;
// read-side synchronizers for toggle
reg         len_toggle_sync1;
reg         len_toggle_sync2;
reg         len_toggle_sync2_d;
reg  [15:0] len_sampled;
wire [23:0]  app_tx_data_reg;


wire  [15:0] fifo_read_data_cnt_wire;
assign fifo_read_data_cnt_wire =fifo_read_data_cnt ;
assign app_tx_data = (sd2pc_en == 0 ) ? app_tx_data_reg [7:0] :(fifo_read_data_cnt_wire == 3 )? app_tx_data_reg [7:0] : ((fifo_read_data_cnt_wire == 2 )? app_tx_data_reg [15:8] : ((fifo_read_data_cnt_wire == 1 )? app_tx_data_reg [23:16] : 0));



//assign app_tx_data = app_tx_data_reg;

reg [1:0]   STATE;
localparam  WAIT_UDP_DATA   = 2'd0;
localparam  WAIT_ACK        = 2'd1;
localparam  SEND_UDP_DATA   = 2'd2;
localparam  DELAY           = 2'd3;

// assign udp_packet_fifo_data_cnt = 1;



//ram_fifo#
//(
//	.DEVICE       	(DEVICE       	),//"PH1","EG4","SF1","EF2","EF3","AL"
//	.DATA_WIDTH_W 	(8 				),//写数据位宽
//	.ADDR_WIDTH_W 	(12 			),//写地址位宽
//	.DATA_WIDTH_R 	(8 				),//读数据位宽
//	.ADDR_WIDTH_R 	(12 			),//读地址位宽
//	.SHOW_AHEAD_EN	(1				)//普通/SHOWAHEAD模式
//)
//udp_packet_fifo
//(
//	.rst			(reset				), 
//	.di				(app_rx_data[7:0]		), 
//	.clkw			(app_rx_clk			), 
//	.we				(app_rx_data_valid	),
//	.clkr			(app_tx_clk			), 
//	.re				(app_tx_data_read	), 
//	.do				(app_tx_data_reg[7:0]	), 
//	.empty_flag		(					), 
//	.full_flag		(					), 
//	.wrusedw		(					), 
//	.rdusedw		(udp_packet_fifo_data_cnt)
//);


wire empty_flag;

ram_fifo#
(
	.DEVICE       	(DEVICE       	),//"PH1","EG4","SF1","EF2","EF3","AL"
	.DATA_WIDTH_W 	(24				),//写数据位宽
	.ADDR_WIDTH_W 	(12 			),//写地址位宽
	.DATA_WIDTH_R 	(24 			),//读数据位宽
	.ADDR_WIDTH_R 	(12 			),//读地址位宽
	.SHOW_AHEAD_EN	(1				)//普通/SHOWAHEAD模式
)
udp_packet_fifo_sd2pc
(
	.rst			(reset				), 
	.di				(app_rx_data		), 
	.clkw			(app_rx_clk			), 
	.we				(app_rx_data_valid	),
	.clkr			(app_tx_clk			), 
	.re				(app_tx_data_read	), 
	.do				(app_tx_data_reg	), 
	.empty_flag		(	empty_flag				), 
	.full_flag		(full_flag					), 
	.wrusedw		(	udp_wrusedw				), 
	.rdusedw		(udp_packet_fifo_data_cnt)//udp_packet_fifo_data_cnt)
);



// write-side: capture length and toggle on first valid (app_rx_clk domain)
always @(posedge app_rx_clk or posedge reset) begin
	if (reset) begin
		app_rx_data_valid_d <= 1'b0;
		app_rx_len_w <= 16'd0;
		len_toggle_w <= 1'b0;
	end else begin
		app_rx_data_valid_d <= app_rx_data_valid;
		// detect rising edge of app_rx_data_valid as packet start
		if (app_rx_data_valid && ~app_rx_data_valid_d) begin
			app_rx_len_w <= app_rx_data_length;
			len_toggle_w <= ~len_toggle_w; // notify reader a new length is available
		end
	end
end

// read-side: synchronize toggle and sample the length into read-domain registers
always @(posedge app_tx_clk or posedge reset) begin
	if (reset) begin
		len_toggle_sync1 <= 1'b0;
		len_toggle_sync2 <= 1'b0;
		len_toggle_sync2_d <= 1'b0;
		len_sampled <= 16'd0;
		udp_data_length_reg_ff1 <= 16'd0;
		udp_data_length_reg_ff2 <= 16'd0;
	end else begin
		// double-flop synchronize the toggle coming from write domain
		len_toggle_sync1 <= len_toggle_w;
		len_toggle_sync2 <= len_toggle_sync1;

		// when synchronized toggle changes, sample the write-side length
		if (len_toggle_sync2 != len_toggle_sync2_d) begin
			len_sampled <= app_rx_len_w; // sample multi-bit length after toggle
			udp_data_length_reg_ff1 <= app_rx_len_w;
			udp_data_length_reg_ff2 <= udp_data_length_reg_ff1;
		end else begin
			// advance pipeline as usual
			udp_data_length_reg_ff2 <= udp_data_length_reg_ff1;
		end

		len_toggle_sync2_d <= len_toggle_sync2;
	end
end


reg [19:0]tx_cnt ;//synthesis keep
always@(posedge app_tx_clk or posedge reset)
begin
	if(reset) begin
		tx_cnt <= 20'd0;
	end	
	else if(app_tx_data_valid)
	begin 
    tx_cnt<=tx_cnt+1;
	end
end

reg [15:0]cnt;

always@(posedge app_tx_clk or posedge reset)
begin
	if(reset) begin
		app_tx_data_request <= 1'b0;
		app_tx_data_read 	<= 1'b0;
		app_tx_data_valid 	<= 1'b0;
		fifo_read_data_cnt 	<= 16'd0;
		udp_data_length 	<= 16'd0;
        cnt <=16'b0;
		STATE 				<= WAIT_UDP_DATA;
	end
	else begin
        if( sd2pc_en == 0 )begin
        	   case(STATE)
        			WAIT_UDP_DATA: // 0
        				begin
        					if((udp_packet_fifo_data_cnt > 12'd0) && (~app_rx_data_valid) && udp_tx_ready) begin
        						app_tx_data_request <= 1'b1;
        						STATE 				<= WAIT_ACK;
        					end
        					else begin
        						app_tx_data_request <= 1'b0;
        						STATE 				<= WAIT_UDP_DATA;
        					end
        				end
        			WAIT_ACK: // 1
        				begin
        				   if(app_tx_ack) begin
        						app_tx_data_request <= 1'b0;
        						app_tx_data_read 	<= 1'b1;
        						app_tx_data_valid 	<= 1'b1;
        						udp_data_length 	<= udp_data_length_reg_ff2;//
        						STATE 				<= SEND_UDP_DATA;
        					end
        					else begin
        						app_tx_data_request <= 1'b1;
        						app_tx_data_read	<= 1'b0;
        						app_tx_data_valid 	<= 1'b0;
        						udp_data_length 	<= 16'd0;
        						STATE 				<= WAIT_ACK;
        					end
        				end
        			SEND_UDP_DATA: // 2
        				begin
        					if(fifo_read_data_cnt == (udp_data_length_reg_ff2 - 1'b1)) begin
        						fifo_read_data_cnt 	<= 16'd0;
        						app_tx_data_valid 	<= 1'b0;
        						app_tx_data_read 	<= 1'b0;
        						STATE 				<= WAIT_UDP_DATA;
        					end
        					else begin
        						fifo_read_data_cnt 	<= fifo_read_data_cnt + 1'b1;
        						app_tx_data_valid  	<= 1'b1;
        						app_tx_data_read 	<= 1'b1;
        						STATE 				<= SEND_UDP_DATA;
        					end						
        				end
        			DELAY:
        				begin
        					if(app_rx_data_valid)
        						STATE 	<= WAIT_UDP_DATA;
        					else
        						STATE 	<= DELAY;
        				end
        			default: STATE 		<= WAIT_UDP_DATA;
        		endcase
       end
       else if(sd2pc_en)begin 
                case(STATE)
			WAIT_UDP_DATA: // 0
				begin
                    cnt<=16'b0;
					if((udp_packet_fifo_data_cnt > 12'd0)  && (~app_rx_data_valid) && udp_tx_ready) begin
                  //if(!empty_flag && (~app_rx_data_valid) && udp_tx_ready) begin
                   // if( (~app_rx_data_valid) && udp_tx_ready) begin
						app_tx_data_request <= 1'b1;
						STATE 				<= WAIT_ACK;
					end
					else begin
						app_tx_data_request <= 1'b0;
     
						STATE 				<= WAIT_UDP_DATA;
					end
				end
			WAIT_ACK: // 1
				begin
				   if(app_tx_ack) begin
						app_tx_data_request <= 1'b0;
						app_tx_data_read 	<= 1'b1;
						app_tx_data_valid 	<= 1'b0;
						udp_data_length 	<= udp_data_length_reg_ff2;//
						STATE 				<= SEND_UDP_DATA;
					end
					else begin
						app_tx_data_request <= 1'b1;
						app_tx_data_read	<= 1'b0;
						app_tx_data_valid 	<= 1'b0;
						udp_data_length 	<= 16'd0;
						STATE 				<= WAIT_ACK;
					end
				end
			SEND_UDP_DATA: // 2
				begin
					if(fifo_read_data_cnt == (udp_data_length_reg_ff2 )) begin
						fifo_read_data_cnt 	<= 16'd0;
						app_tx_data_valid 	<= 1'b0;
						app_tx_data_read 	<= 1'b0;
						STATE 				<= DELAY;
					end
					else  if (fifo_read_data_cnt == 0 )begin
						fifo_read_data_cnt 	<= fifo_read_data_cnt + 1'b1;
						app_tx_data_valid  	<= 1'b1;
						app_tx_data_read 	<= 1'b0;
						STATE 				<= SEND_UDP_DATA;
					end		
					else begin
						fifo_read_data_cnt 	<= fifo_read_data_cnt + 1'b1;
						app_tx_data_valid  	<= 1'b1;
						app_tx_data_read 	<= 1'b0;
						STATE 				<= SEND_UDP_DATA;
					end				
				end
			DELAY:
				begin
					if(cnt<16'h00000fff)begin
                    	cnt<=cnt+1'b1;
						STATE 	<= DELAY;
                        end
					else
						STATE 	<= WAIT_UDP_DATA;
				end
			default: STATE 		<= WAIT_UDP_DATA;
		endcase
       end 
    end            
end

endmodule
