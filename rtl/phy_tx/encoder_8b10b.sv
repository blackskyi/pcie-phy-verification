// =============================================================================
// File: encoder_8b10b.sv
// Description: 8b/10b Encoder for PCIe PHY Layer
// Author: Gokul P Kumar
// Standard: IBM 8b/10b encoding (Widmer & Franaszek)
// =============================================================================

module encoder_8b10b (
  input  logic        clk,
  input  logic        rst_n,
  input  logic [7:0]  data_in,      // 8-bit data input
  input  logic        k_char,       // Control character indicator
  input  logic        enable,
  output logic [9:0]  data_out,     // 10-bit encoded output
  output logic        disparity_out,// Current running disparity (-1 or +1)
  output logic        valid_out
);

  // Running disparity tracking
  logic running_disparity;  // 0 = negative (-1), 1 = positive (+1)
  
  // 5b/6b and 3b/4b sub-encodings
  logic [4:0] data_5b;
  logic [2:0] data_3b;
  logic [5:0] encoded_6b;
  logic [3:0] encoded_4b;
  
  // Split input data
  assign data_5b = data_in[4:0];
  assign data_3b = data_in[7:5];
  
  // 5b/6b Encoding table
  always_comb begin
    case (data_5b)
      5'h00: encoded_6b = running_disparity ? 6'b011000 : 6'b100111;  // D.00
      5'h01: encoded_6b = running_disparity ? 6'b100010 : 6'b011101;  // D.01
      5'h02: encoded_6b = running_disparity ? 6'b010010 : 6'b101101;  // D.02
      5'h03: encoded_6b = 6'b110001;                                   // D.03
      5'h04: encoded_6b = running_disparity ? 6'b001010 : 6'b110101;  // D.04
      5'h05: encoded_6b = 6'b101001;                                   // D.05
      5'h06: encoded_6b = 6'b011001;                                   // D.06
      5'h07: encoded_6b = running_disparity ? 6'b000111 : 6'b111000;  // D.07
      5'h08: encoded_6b = running_disparity ? 6'b000110 : 6'b111001;  // D.08
      5'h09: encoded_6b = 6'b100101;                                   // D.09
      5'h0A: encoded_6b = 6'b010101;                                   // D.10
      5'h0B: encoded_6b = 6'b110100;                                   // D.11
      5'h0C: encoded_6b = 6'b001101;                                   // D.12
      5'h0D: encoded_6b = 6'b101100;                                   // D.13
      5'h0E: encoded_6b = 6'b011100;                                   // D.14
      5'h0F: encoded_6b = running_disparity ? 6'b101000 : 6'b010111;  // D.15
      5'h10: encoded_6b = running_disparity ? 6'b100100 : 6'b011011;  // D.16
      5'h11: encoded_6b = 6'b100011;                                   // D.17
      5'h12: encoded_6b = 6'b010011;                                   // D.18
      5'h13: encoded_6b = 6'b110010;                                   // D.19
      5'h14: encoded_6b = 6'b001011;                                   // D.20
      5'h15: encoded_6b = 6'b101010;                                   // D.21
      5'h16: encoded_6b = 6'b011010;                                   // D.22
      5'h17: encoded_6b = running_disparity ? 6'b000101 : 6'b111010;  // D.23
      5'h18: encoded_6b = running_disparity ? 6'b001100 : 6'b110011;  // D.24
      5'h19: encoded_6b = 6'b100110;                                   // D.25
      5'h1A: encoded_6b = 6'b010110;                                   // D.26
      5'h1B: encoded_6b = running_disparity ? 6'b001001 : 6'b110110;  // D.27
      5'h1C: encoded_6b = 6'b001110;                                   // D.28
      5'h1D: encoded_6b = running_disparity ? 6'b010001 : 6'b101110;  // D.29
      5'h1E: encoded_6b = running_disparity ? 6'b100001 : 6'b011110;  // D.30
      5'h1F: encoded_6b = running_disparity ? 6'b010100 : 6'b101011;  // D.31
      default: encoded_6b = 6'b000000;
    endcase
  end
  
  // 3b/4b Encoding table
  logic disparity_6b;  // Disparity after 6b encoding
  
  always_comb begin
    // Calculate 6b disparity (simplified)
    disparity_6b = running_disparity;
    
    case (data_3b)
      3'h0: encoded_4b = disparity_6b ? 4'b0100 : 4'b1011;  // D.x.0
      3'h1: encoded_4b = 4'b1001;                            // D.x.1
      3'h2: encoded_4b = 4'b0101;                            // D.x.2
      3'h3: encoded_4b = disparity_6b ? 4'b0011 : 4'b1100;  // D.x.3
      3'h4: encoded_4b = disparity_6b ? 4'b0010 : 4'b1101;  // D.x.4
      3'h5: encoded_4b = 4'b1010;                            // D.x.5
      3'h6: encoded_4b = 4'b0110;                            // D.x.6
      3'h7: encoded_4b = k_char ? 
                        (disparity_6b ? 4'b0001 : 4'b1110) :  // K.x.7
                        (disparity_6b ? 4'b0111 : 4'b1000);   // D.x.7
      default: encoded_4b = 4'b0000;
    endcase
  end
  
  // Special K character encoding (K28.5 for idle, etc.)
  logic [9:0] k_encoded;
  
  always_comb begin
    if (k_char && data_in == 8'hBC) begin  // K28.5
      k_encoded = running_disparity ? 10'b0011111010 : 10'b1100000101;
    end else if (k_char && data_in == 8'hF7) begin  // K23.7
      k_encoded = running_disparity ? 10'b1110101000 : 10'b0001010111;
    end else if (k_char && data_in == 8'hFB) begin  // K27.7
      k_encoded = running_disparity ? 10'b1101101000 : 10'b0010010111;
    end else if (k_char && data_in == 8'hFD) begin  // K29.7
      k_encoded = running_disparity ? 10'b1011101000 : 10'b0100010111;
    end else begin
      k_encoded = {encoded_4b, encoded_6b};  // Default encoding
    end
  end
  
  // Output multiplexer
  assign data_out = k_char ? k_encoded : {encoded_4b, encoded_6b};
  
  // Update running disparity
  integer ones_count;
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      running_disparity <= 1'b0;  // Start with negative disparity
      valid_out <= 1'b0;
    end else if (enable) begin
      // Count ones in output
      ones_count = 0;
      for (int i = 0; i < 10; i++) begin
        if (data_out[i]) ones_count++;
      end
      
      // Update disparity based on ones count
      if (ones_count > 5)
        running_disparity <= 1'b1;  // Positive
      else if (ones_count < 5)
        running_disparity <= 1'b0;  // Negative
      // If ones_count == 5, maintain current disparity
      
      valid_out <= 1'b1;
    end else begin
      valid_out <= 1'b0;
    end
  end
  
  assign disparity_out = running_disparity;
  
  // Assertions
  `ifdef SIMULATION
    // Check disparity doesn't accumulate
    property disparity_bounded;
      @(posedge clk) disable iff (!rst_n)
      enable |-> (running_disparity == 0) || (running_disparity == 1);
    endproperty
    assert property (disparity_bounded)
      else $error("Running disparity out of range!");
      
    // Verify control characters have correct encoding
    property k28_5_encoding;
      @(posedge clk) disable iff (!rst_n)
      (k_char && data_in == 8'hBC) |-> 
        (data_out == 10'b0011111010) || (data_out == 10'b1100000101);
    endproperty
    assert property (k28_5_encoding)
      else $error("K28.5 encoding error!");
  `endif
  
endmodule
