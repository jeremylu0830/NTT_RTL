module BU (
    input  [22:0] X,        // 23-bit input X
    input  [22:0] Y,        // 23-bit input Y
    input  [22:0] z,        // 23-bit twiddle factor
    output [22:0] NTT_a,    // (X + (z*Y)) mod q
    output [22:0] NTT_b     // (X - (z*Y)) mod q
);

    parameter q = 24'd8380417;

    wire [23:0] zY_mod; // (z * Y) mod q - 24-bit 配合 Mul_Mod 輸出

    // 步驟 1: 模乘法 (z * Y) mod q
    Mul_Mod mul_inst (
        .A(z),
        .B(Y),
        .Z(zY_mod)
    );

    // 步驟 2: 模加法 (X + zY) mod q
    // 注意：zY_mod 已經是 mod q 的結果，最大值是 q-1 = 8380416
    // X 最大也是 8380416，所以 X + zY_mod 最大是 16760832
    wire [24:0] sum_temp;
    assign sum_temp = {1'b0, X} + zY_mod;
    assign NTT_a = (sum_temp >= q) ? (sum_temp - q) : sum_temp[22:0];

    // 步驟 3: 模減法 (X - zY) mod q
    wire [24:0] diff_temp;
    assign diff_temp = (X >= zY_mod[22:0]) ? 
                       ({2'b0, X} - {1'b0, zY_mod}) : 
                       ({2'b0, X} + q - {1'b0, zY_mod});
    assign NTT_b = diff_temp[22:0];

endmodule