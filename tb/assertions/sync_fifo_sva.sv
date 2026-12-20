`timescale 1ns / 1ps

module sync_fifo_sva #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH = 16,
    localparam int LEVEL_WIDTH = $clog2(DEPTH + 1)
) (
    input logic                   clk,
    input logic                   rst_n,
    input logic                   wr_en,
    input logic [DATA_WIDTH-1:0]  wr_data,
    input logic                   rd_en,
    input logic [DATA_WIDTH-1:0]  rd_data,
    input logic                   rd_valid,
    input logic                   full,
    input logic                   empty,
    input logic [LEVEL_WIDTH-1:0] level
);

  logic wr_accept;
  logic rd_accept;

  assign rd_accept = rd_en && !empty;
  // At full, a write is accepted only when a simultaneous read frees a slot.
  assign wr_accept = wr_en && (!full || rd_accept);

  default clocking cb @(posedge clk);
  endclocking
  default disable iff (!rst_n);

  ap_flags_exclusive:
    assert property (!(full && empty))
      else $error("FIFO cannot be full and empty simultaneously");

  ap_level_in_range:
    assert property (level <= LEVEL_WIDTH'(DEPTH))
      else $error("FIFO level exceeded DEPTH");

  ap_empty_level:
    assert property (empty |-> level == '0)
      else $error("empty asserted with non-zero level");

  ap_full_level:
    assert property (full |-> level == LEVEL_WIDTH'(DEPTH))
      else $error("full asserted before the FIFO reached DEPTH");

  ap_underflow_blocked:
    assert property ((empty && rd_en) |=> !rd_valid)
      else $error("Read completed while FIFO was empty");

  ap_overflow_blocked:
    assert property ((full && wr_en && !rd_en) |=>
                     (full && level == LEVEL_WIDTH'(DEPTH)))
      else $error("Write while full without a read changed FIFO occupancy");

  ap_accepted_write_data_known:
    assert property (wr_accept |-> !$isunknown(wr_data))
      else $error("Accepted write data contains X/Z");

  ap_valid_read_data_known:
    assert property (rd_valid |-> !$isunknown(rd_data))
      else $error("Valid read data contains X/Z");

  // The occupancy transition checks the externally visible effect of every
  // accepted operation. This also catches pointer accounting errors across
  // wraparound without coupling the checker to DUT-internal pointer names.
  ap_level_tracks_acceptance:
    assert property (1'b1 |=>
      int'(level) == (int'($past(level)) + int'($past(wr_accept)) - int'($past(rd_accept))))
      else $error("FIFO occupancy did not match accepted read/write operations");

  cp_full_simultaneous_read_write:
    cover property (full && wr_en && rd_en);

  cp_empty_simultaneous_read_write:
    cover property (empty && wr_en && rd_en);

  cp_partial_simultaneous_read_write:
    cover property (!full && !empty && wr_en && rd_en);

  cp_consecutive_depth_writes:
    cover property (wr_accept[*DEPTH]);

  cp_consecutive_depth_reads:
    cover property (rd_accept[*DEPTH]);

  cp_overflow_attempt:
    cover property (full && wr_en && !rd_en);

  cp_underflow_attempt:
    cover property (empty && rd_en && !wr_en);

  cp_normal_write:
    cover property (wr_accept && !rd_en);

  cp_normal_read:
    cover property (rd_accept && !wr_en);

  cp_reset_asserted:
    cover property (!rst_n);

  cp_reset_release:
    cover property ($rose(rst_n));

endmodule
