module FA(
	input 	   x,
	input 	   y,
	input 	c_in,
	output     s, 
	output  c_out
);

/*
	Write Your Design Here ~
*/
wire ha1_s, ha1_c; // 第一個 Half Adder 的和與進位
wire ha2_s, ha2_c; // 第二個 Half Adder 的和與進位

HA ha1(.x(x),.y(y),.s(ha1_s),.c(ha1_c));
HA ha2(.x(ha1_s),.y(c_in),.s(ha2_s),.c(ha2_c));

assign s = ha2_s;
assign c_out = ha1_c | ha2_c;

endmodule

