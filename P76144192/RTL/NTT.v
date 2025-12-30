module NTT (
    input clk, rst,
    input input_valid,
    output reg input_ready,
    input [22:0] input_data,
    output reg [7:0] tf_addr,
    input [22:0] tf_data,
    output reg output_valid,
    output reg [22:0] output_data
);
    reg compute_done;
    // 狀態定義
    parameter IDLE = 2'b00, LOAD = 2'b01, COMPUTE = 2'b10, STORE = 2'b11;
    reg [1:0] state, next_state;
    
    // COMPUTE 子狀態
    reg [2:0] sub_state;
    parameter S_READ_X = 3'd0, S_READ_Y = 3'd1, S_WAIT = 3'd2, 
              S_WRITE_A = 3'd3, S_WRITE_B = 3'd4;

    // 記憶體與計數器
    reg [22:0] mem [0:255]; 
    reg [7:0] load_cnt, out_cnt; 
    reg [7:0] len_cnt, start_cnt, j_cnt, m_cnt;
    reg [3:0] stage_cnt; // 追蹤 stage 數量

    // BU 介面訊號
    reg [22:0] bu_x, bu_y;
    wire [22:0] bu_a, bu_b;
    BU butterfly_inst (
        .X(bu_x), 
        .Y(bu_y), 
        .z(tf_data), 
        .NTT_a(bu_a), 
        .NTT_b(bu_b)
    );

    // --- 狀態轉移邏輯（純組合邏輯）---
    always @(*) begin
        case (state)
            IDLE:    next_state = (input_valid) ? LOAD : IDLE;
            LOAD:    next_state = (load_cnt == 8'd255 && input_valid) ? COMPUTE : LOAD;
            COMPUTE: next_state = (compute_done) ? STORE : COMPUTE;
            STORE:   next_state = (out_cnt == 8'd255) ? IDLE : STORE;
            default: next_state = IDLE;
        endcase
    end

    // --- 狀態暫存器 ---
    always @(posedge clk or posedge rst) begin
        if (rst) 
            state <= IDLE;
        else 
            state <= next_state;
    end

    // --- 核心控制邏輯 ---
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            load_cnt    <= 8'd0;
            out_cnt     <= 8'd0;
            len_cnt     <= 8'd128;
            start_cnt   <= 8'd0;
            j_cnt       <= 8'd0;
            m_cnt       <= 8'd1;
            stage_cnt   <= 4'd0;
            compute_done<= 1'b0;
            input_ready <= 1'b0;
            output_valid<= 1'b0;
            sub_state   <= S_READ_X;
            tf_addr     <= 8'd0;
        end else begin
            case (state)
                IDLE: begin
                    input_ready <= 1'b1;
                    output_valid<= 1'b0;
                    load_cnt    <= 8'd0;
                    out_cnt     <= 8'd0;
                    len_cnt     <= 8'd128;
                    start_cnt   <= 8'd0;
                    j_cnt       <= 8'd0;
                    m_cnt       <= 8'd1;
                    compute_done <= 1'b0;
                    stage_cnt   <= 4'd0;
                    sub_state   <= S_READ_X;
                end

                LOAD: begin
                    if (input_valid && input_ready) begin
                        mem[load_cnt] <= input_data;
                        if (load_cnt == 8'd255) begin
                            input_ready <= 1'b0;
                            load_cnt <= 8'd0; // 為下次準備
                        end else begin
                            load_cnt <= load_cnt + 1;
                        end
                    end
                end

                COMPUTE: begin
                    case (sub_state)
                        S_READ_X: begin
                            bu_x <= mem[start_cnt + j_cnt];
                            tf_addr <= m_cnt;
                            sub_state <= S_READ_Y;
                        end
                        
                        S_READ_Y: begin
                            bu_y <= mem[start_cnt + j_cnt + len_cnt];
                            sub_state <= S_WAIT;
                        end
                        
                        S_WAIT: begin
                            // 等待 BU 組合邏輯穩定
                            sub_state <= S_WRITE_A;
                        end
                        
                        S_WRITE_A: begin
                            mem[start_cnt + j_cnt] <= bu_a;
                            sub_state <= S_WRITE_B;
                        end
                        
                        S_WRITE_B: begin
                            mem[start_cnt + j_cnt + len_cnt] <= bu_b;
                            
                            // 更新內層迴圈 j
                            if (j_cnt < (len_cnt - 1)) begin
                                j_cnt <= j_cnt + 1;
                                sub_state <= S_READ_X;
                            end 
                            // 更新中層迴圈 start
                            else if (start_cnt + (len_cnt << 1) < 256) begin
                                j_cnt <= 0;
                                start_cnt <= start_cnt + (len_cnt << 1);
                                m_cnt <= m_cnt + 1;
                                sub_state <= S_READ_X;
                            end 
                            // 進入下一個 stage
                            else begin
                                j_cnt     <= 0;
                                start_cnt <= 0;

                                if (len_cnt == 8'd1) begin
                                    // ★ 最後一個 stage 做完了：下一拍直接進 STORE
                                    compute_done <= 1'b1;

                                    // 下面這些可留可不留（留著更安全）
                                    len_cnt   <= 8'd1;     // 不要變 0
                                    stage_cnt <= 4'd8;     // 只是紀錄用
                                    // ★ 重要：不要再 m_cnt++（否則變 256 會 overflow）
                                end else begin
                                    // 正常進下一 stage
                                    m_cnt     <= m_cnt + 1;
                                    len_cnt   <= len_cnt >> 1;
                                    stage_cnt <= stage_cnt + 1;
                                end

                                sub_state <= S_READ_X;
                            end

                        end
                    endcase
                end

                STORE: begin
                    output_valid <= 1'b1;
                    output_data <= mem[out_cnt];
                    out_cnt <= out_cnt + 8'd1;
                    // 注意：即使 out_cnt == 255，這個 cycle 仍要輸出
                    // 下個 cycle 才會回到 IDLE
                end
            endcase
        end
    end

endmodule