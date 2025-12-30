module Mul_Mod (
    input  [22:0] A,   // 23-bit input A
    input  [22:0] B,   // 23-bit input B
    output [23:0] Z    // 24-bit output Z
);

// Parameters
parameter MODULUS = 24'd8380417;

// Intermediate wires with correct bit widths
wire [45:0] w1, w2, w3, u;     // Intermediate multiplication results & sum
wire [23:0] v;                 // Extract high bits for modular reduction
wire [24:0] v1;                // Result of addition (needs extra bit)
wire [34:0] v2;                // Concatenation result
wire [25:0] v3, v4, v5;        // Shift and add results
wire [34:0] v6;                // Final combination
wire [23:0] w;                 // Extracted bits for final processing
wire [10:0] w1_internal;       // Subtraction result
wire [23:0] x;                 // Intermediate result
wire [23:0] y;                 // First subtraction result
wire [23:0] y1;                // Second subtraction result (needs sign bit)

// ============================================================
// Step 1: Compute A * B using segmented multiplication (unchanged)
// ============================================================
wire [5:0] b1 = B[22:17];

wire [16:0] b2 = B[16:0];
assign w1 =
    (b1[0] ? (A << 0) : 0) +
    (b1[1] ? (A << 1) : 0) +
    (b1[2] ? (A << 2) : 0) +
    (b1[3] ? (A << 3) : 0) +
    (b1[4] ? (A << 4) : 0) +
    (b1[5] ? (A << 5) : 0);

wire [39:0] p0  = b2[0]  ? (A << 0)  : 40'd0;
wire [39:0] p1  = b2[1]  ? (A << 1)  : 40'd0;
wire [39:0] p2  = b2[2]  ? (A << 2)  : 40'd0;
wire [39:0] p3  = b2[3]  ? (A << 3)  : 40'd0;
wire [39:0] p4  = b2[4]  ? (A << 4)  : 40'd0;
wire [39:0] p5  = b2[5]  ? (A << 5)  : 40'd0;
wire [39:0] p6  = b2[6]  ? (A << 6)  : 40'd0;
wire [39:0] p7  = b2[7]  ? (A << 7)  : 40'd0;
wire [39:0] p8  = b2[8]  ? (A << 8)  : 40'd0;
wire [39:0] p9  = b2[9]  ? (A << 9)  : 40'd0;
wire [39:0] p10 = b2[10] ? (A << 10) : 40'd0;
wire [39:0] p11 = b2[11] ? (A << 11) : 40'd0;
wire [39:0] p12 = b2[12] ? (A << 12) : 40'd0;
wire [39:0] p13 = b2[13] ? (A << 13) : 40'd0;
wire [39:0] p14 = b2[14] ? (A << 14) : 40'd0;
wire [39:0] p15 = b2[15] ? (A << 15) : 40'd0;
wire [39:0] p16 = b2[16] ? (A << 16) : 40'd0;

wire [39:0] s0 = p0 + p1;
wire [39:0] s1 = p2 + p3;
wire [39:0] s2 = p4 + p5;
wire [39:0] s3 = p6 + p7;
wire [39:0] s4 = p8 + p9;
wire [39:0] s5 = p10 + p11;
wire [39:0] s6 = p12 + p13;
wire [39:0] s7 = p14 + p15;

wire [39:0] s8  = s0 + s1;
wire [39:0] s9  = s2 + s3;
wire [39:0] s10 = s4 + s5;
wire [39:0] s11 = s6 + s7;

wire [39:0] s12 = s8  + s9;
wire [39:0] s13 = s10 + s11;

assign w2 = s12 + s13 + p16;

assign w3 = w1 << 17;          // Shift w1 left by 17 positions

// ---------- u = w2 + w3  (via RCA_48bit) ----------
wire [47:0] sum_u;  wire c_u;
wire [47:0] w2_ext = {2'b00, w2};   // 48 = 2 + 46
wire [47:0] w3_ext = {2'b00, w3};
RCA_48bit add_u (.x(w2_ext), .y(w3_ext), .c_in(1'b0), .s(sum_u), .c_out(c_u));
assign u = sum_u[45:0];

// ============================================================
// Step 2: Extract upper bits for modular reduction
// ============================================================
assign v = u[45:22];

// ============================================================
// Step 3: v1 = v + v[23:10]  (via RCA_48bit)
// ============================================================
wire [47:0] sum_v1; wire c_v1;
wire [47:0] v_ext    = {24'b0, v};            // put v in low 24 bits
wire [47:0] vsh_ext  = {34'b0, v[23:10]};     // 14-bit slice to LSB
RCA_48bit add_v1 (.x(v_ext), .y(vsh_ext), .c_in(1'b0), .s(sum_v1), .c_out(c_v1));
assign v1 = sum_v1[24:0];

assign v2 = {v1[24:0], v[9:0]};               // concat (unchanged)

// ============================================================
// Step 4: v4 = v3 + v ;  v5 = v4 + v[23:1]  (via RCA_48bit)
// ============================================================
assign v3 = v << 1;

wire [47:0] sum_v4; wire c_v4;
wire [47:0] v3_ext   = {22'b0, v3};           // 26 bits -> LSB
wire [47:0] v_ext2   = {24'b0, v};            // 24 bits -> LSB
RCA_48bit add_v4 (.x(v3_ext), .y(v_ext2), .c_in(1'b0), .s(sum_v4), .c_out(c_v4));
assign v4 = sum_v4[25:0];

wire [47:0] sum_v5; wire c_v5;
wire [47:0] v4_ext   = {22'b0, v4};           // 26 bits
wire [47:0] vrs1_ext = {25'b0, v[23:1]};      // 23 bits
RCA_48bit add_v5 (.x(v4_ext), .y(vrs1_ext), .c_in(1'b0), .s(sum_v5), .c_out(c_v5));
assign v5 = sum_v5[25:0];

// ============================================================
// Step 4.5: v6 = v5[25:12] + v2  (via RCA_48bit)
// ============================================================
wire [47:0] sum_v6; wire c_v6;
wire [47:0] v5slice_ext = {34'b0, v5[25:12]}; // 14 bits
wire [47:0] v2_ext      = {13'b0, v2};        // 35 bits
RCA_48bit add_v6 (.x(v5slice_ext), .y(v2_ext), .c_in(1'b0), .s(sum_v6), .c_out(c_v6));
assign v6 = sum_v6[34:0];

// ============================================================
// Step 5: Extract and process final bits (unchanged)
// ============================================================
assign w = v6[34:11];
/* w1_internal = w[23:13] - w[10:0]  via RCA_48bit (two's complement) */
wire [47:0] sum_w1; wire c_w1;
wire [47:0] w_hi_ext = {37'b0, w[23:13]};     // 11 bits
wire [47:0] w_lo_ext = {37'b0, w[10:0]};
RCA_48bit sub_w1 (.x(w_hi_ext), .y(~w_lo_ext), .c_in(1'b1), .s(sum_w1), .c_out(c_w1));
assign w1_internal = sum_w1[10:0];

// ============================================================
// Step 6: Reconstruct intermediate result (unchanged)
// ============================================================
assign x[23]    = w1_internal[10] ^ w[0];
assign x[22:13] = w1_internal[9:0];
assign x[12:0]  = w[12:0];

// ============================================================
// Step 7: y = u[23:0] - x ;  y1 = y - MODULUS  (via RCA_48bit)
// ============================================================
wire [47:0] sum_y;  wire c_y;
wire [47:0] u24_ext    = {24'b0, u[23:0]};
wire [47:0] x_ext      = {24'b0, x};
RCA_48bit sub_y  (.x(u24_ext), .y(~x_ext), .c_in(1'b1), .s(sum_y), .c_out(c_y));
assign y = sum_y[23:0];

wire [47:0] sum_y1; wire c_y1;
wire [47:0] y_ext       = {24'b0, y};
wire [47:0] mod_ext     = {24'b0, MODULUS[23:0]};
RCA_48bit sub_y1 (.x(y_ext), .y(~mod_ext), .c_in(1'b1), .s(sum_y1), .c_out(c_y1));
assign y1 = sum_y1[23:0];

// ============================================================
// Step 8: Select final result based on sign (unchanged)
// ============================================================
assign Z = y1[23] ? y : y1;

endmodule



module RCA_48bit(
    input  [47:0] x, y,
    input  c_in,
    output [47:0] s,
    output c_out
);
    // 讓 Quartus 自動選用最快的 Carry Chain 資源
    assign {c_out, s} = x + y + c_in;
endmodule
