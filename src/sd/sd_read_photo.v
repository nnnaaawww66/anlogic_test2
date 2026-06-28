module sd_read_photo(
    input                clk           ,  
    input                rst_n         ,  

    input        [23:0]  ddr_max_addr  ,  
    input        [15:0]  sd_sec_num    ,  
    input                rd_busy       ,  
    input                sd_rd_val_en  ,  
    input        [15:0]  sd_rd_val_data,  
    output  reg          rd_start_en   ,  
    output  reg  [31:0]  rd_sec_addr   ,  
    output  reg          sdr_wr_en     ,  
    output       [23:0]  sdr_wr_data   ,  
    input                full_flag_sdr
    );

// ========== 参数定义 ==========
parameter PHOTO_SECTION_ADDR0 = 32'd34944;  // 第一张图片扇区起始地址

// BMP 头部大小（字节）
// BMP文件头: 14字节 + BMP信息头: 40字节 + 额外数据: 84字节 = 138字节
parameter BMP_HEAD_NUM = 16'd138;  // BMP 总头部大小（字节）
parameter BMP_HEAD_WORDS = 16'd69; // BMP 头部占用的 16位 数据个数 (138/2=69)

// ========== 寄存器 ==========
reg    [1:0]          rd_flow_cnt      ;  
reg    [15:0]         rd_sec_cnt       ;  
reg                   rd_addr_sw       ;  
reg    [25:0]         delay_cnt        ;  
reg                   bmp_rd_done      ;  

reg                   rd_busy_d0       ;  
reg                   rd_busy_d1       ;  

reg    [1:0]          val_en_cnt       ;  
reg    [15:0]         val_data_t       ;  
reg    [7:0]          bmp_head_cnt     ;  // ⭐ 改为 8 位
reg                   bmp_head_flag    ;  
reg    [23:0]         rgb888_data      ;  
reg    [23:0]         ddr_wr_cnt       ;  
reg    [1:0]          ddr_flow_cnt     ;  

// ========== 线网 ==========
wire                  neg_rd_busy      ;  
      
// ========== 组合逻辑 ==========
assign neg_rd_busy = rd_busy_d1 & (~rd_busy_d0);
assign sdr_wr_data = rgb888_data;

// ========== 同步 rd_busy 信号 ==========
always @(posedge clk or negedge rst_n) begin
    if(rst_n == 1'b0) begin
        rd_busy_d0 <= 1'b0;
        rd_busy_d1 <= 1'b0;
    end
    else begin
        rd_busy_d0 <= rd_busy;
        rd_busy_d1 <= rd_busy_d0;
    end
end

// ========== SD 卡读取流程控制 ==========
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        rd_flow_cnt <= 2'd0;
        rd_addr_sw <= 1'b0;
        rd_sec_cnt <= 16'd0;
        rd_start_en <= 1'b0;
        rd_sec_addr <= 32'd0;
        bmp_rd_done <= 1'b0;
        delay_cnt <= 26'd0;
    end
    else begin
        rd_start_en <= 1'b0;
        case(rd_flow_cnt)
            2'd0 : begin
                if(bmp_rd_done == 1'b0) begin
                    rd_flow_cnt <= rd_flow_cnt + 2'd1;
                    rd_start_en <= 1'b1;
                    rd_sec_addr <= PHOTO_SECTION_ADDR0;
                end
                else
                    rd_flow_cnt <= 2'd0;
            end
            2'd1 : begin
                if(neg_rd_busy) begin                          
                    rd_sec_cnt <= rd_sec_cnt + 1'b1;
                    rd_sec_addr <= rd_sec_addr + 32'd1;
                    if(rd_sec_cnt == sd_sec_num - 1'b1) begin
                        rd_sec_cnt <= 16'd0;
                        rd_flow_cnt <= rd_flow_cnt + 2'd1;
                        bmp_rd_done <= 1'b1;
                    end    
                    else
                        rd_start_en <= 1'b1;                   
                end                    
            end
            2'd2 : begin
                delay_cnt <= delay_cnt + 1'b1;
                if(delay_cnt == 26'd50_000_000 - 26'd1) begin
                    delay_cnt <= 26'd0;
                    rd_flow_cnt <= 2'd0;
                end 
            end    
            default : ;
        endcase    
    end
end

// ========== SD 卡数据转 RGB888 ==========
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        val_en_cnt <= 2'd0;
        val_data_t <= 16'd0; 
        bmp_head_cnt <= 8'd0;     // ⭐ 改为 8 位
        sdr_wr_en <= 1'b0;
        rgb888_data <= 24'd0;
        ddr_wr_cnt <= 24'd0;
        ddr_flow_cnt <= 2'd0;
    end
    else begin
        sdr_wr_en <= 1'b0;
        case(ddr_flow_cnt)
            2'd0 : begin   // BMP 头部（跳过 138 字节）
                if(sd_rd_val_en) begin
                    bmp_head_cnt <= bmp_head_cnt + 1'b1;
                    // ⭐ 138/2 = 69 个 16位 数据
                    if(bmp_head_cnt == BMP_HEAD_WORDS - 1'b1) begin
                        ddr_flow_cnt <= ddr_flow_cnt + 1'b1;
                        bmp_head_cnt <= 8'd0;
                    end    
                end   
            end                
            2'd1 : begin   // BMP 有效像素数据
                if(sd_rd_val_en) begin
                    val_en_cnt <= val_en_cnt + 1'b1;
                    val_data_t <= sd_rd_val_data;                
                    if(val_en_cnt == 2'd1) begin  // 3个16位转2个24位
                        sdr_wr_en <= 1'b1;
                        rgb888_data <= {sd_rd_val_data[15:8], val_data_t[7:0], val_data_t[15:8]}; 
                    end
                    else if(val_en_cnt == 2'd2) begin
                        sdr_wr_en <= 1'b1;
                        rgb888_data <= {sd_rd_val_data[7:0], sd_rd_val_data[15:8], val_data_t[7:0]};
                        val_en_cnt <= 2'd0;
                    end   
                end     
                if(sdr_wr_en) begin
                    ddr_wr_cnt <= ddr_wr_cnt + 1'b1;
                    if(ddr_wr_cnt == ddr_max_addr - 1'b1) begin
                        ddr_wr_cnt <= 24'd0;
                        ddr_flow_cnt <= ddr_flow_cnt + 1'b1;
                    end
                end
            end
            2'd2 : begin // 等待 BMP 图像读取完成
                if(bmp_rd_done)
                    ddr_flow_cnt <= 2'd0;
            end
            default : ;
        endcase
    end
end

endmodule