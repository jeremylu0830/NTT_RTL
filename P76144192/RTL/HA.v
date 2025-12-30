module HA(
	input  x,
	input  y,
	output s, 
	output c
);

/*
	Write Your Design Here ~
*/
assign s = x ^ y;
assign c = x & y;

endmodule
