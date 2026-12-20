module board(input wire CLOCK_50, KEY0,
             output wire [6:0] HEX0, HEX4, HEX5, HEX6, HEX7);
    lenet_v12 system0(.inputs_clock50(CLOCK_50), .inputs_key0(KEY0),
        .displays_hex0(HEX0), .displays_hex4(HEX4), .displays_hex5(HEX5), .displays_hex6(HEX6), .displays_hex7(HEX7));
endmodule
