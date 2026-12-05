`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: IKT, Leibniz University of Hannover
// Engineer: Nehal Baganal Krishna
// 
// Create Date: 11/26/2024 01:42:55 PM
// Design Name: Shesha
// Module Name: aoi_in_switch
// Project Name: Shesha
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
//
// Copyright (c) 2026 Nehal Baganal Krishna
//
// SPDX-License-Identifier: CC-BY-NC-SA-4.0
//
// Licensed under Creative Commons
// Attribution-NonCommercial-ShareAlike 4.0 International.
// https://creativecommons.org/licenses/by-nc-sa/4.0/
//
// Commercial licensing is available by separate agreement.
//
// Publication: ACM CoNEXT 2026
// DOI: https://doi.org/10.1145/3830394
//
// Please cite the original publication when using or
// extending this implementation in academic research.
//////////////////////////////////////////////////////////////////////////////////


module shesha_agg #(
    parameter ADDR_WIDTH = 6,
	parameter DATA_WIDTH = 512,
	parameter PACKET_SIZE_WIDTH = 11,
    parameter KEEP_WIDTH = DATA_WIDTH/8,
    parameter FLOW_ID_SIZE = 8,    //Size of the flow ID was 4 initially
    parameter QUEUE_THRESHOLD = 6, // queue threshold n terms of packet
    parameter MAX_DATA_CHUNK = 4, // this means the max value of the packet length is 4xDATA_WIDTH
    parameter MAX_FLOW_ID = 16,   //num of different flow IDs available
    parameter CLOCK_FREQ_HZ = 100,  // Clock frequency in Hz (e.g., 100 MHz)
    //parameter PACKET_RATE = 10000,  // Desired packet rate in packets per second
    parameter TS_WIDTH = 40, //Width of timestamp and AOI. You need a 36-bit counter to count up to 150 seconds with a clock frequency of 322 MHz.
    //parameter AoI_Threshold = 100, // AoI threshold
    parameter seq_num_size = 24 // Size of the sequence number in the pkt 
)(
	input  wire                   clk_i,
	input  wire                   resetn_i,

    output wire                   s_axis_tready_o_0,
	input  wire                   s_axis_tvalid_i_0,
	input  wire signed [DATA_WIDTH-1:0]  s_axis_tdata_i_0,
    input  wire [KEEP_WIDTH-1:0]  s_axis_tkeep_i_0,
    input  wire                   s_axis_tlast_i_0,
    input  wire [FLOW_ID_SIZE-1:0] s_axis_tuser_i_0,
    
	input  wire                   m_axis_tready_i_0,
	output reg  [DATA_WIDTH-1:0]  m_axis_tdata_o_0,
    output reg  [KEEP_WIDTH-1:0]  m_axis_tkeep_o_0,
    output reg                    m_axis_tlast_o_0,
    output reg                    m_axis_tvalid_o_0,
    
       //in bytes
    output  reg [103:0] m_axis_tuser_o_0,
    output reg m_axis_tuser_valid_o_0
    
    
    
);

reg [PACKET_SIZE_WIDTH-1:0] m_packet_length_o;
localparam PLENGTH_ADDR_WIDTH = ADDR_WIDTH;
reg [PLENGTH_ADDR_WIDTH-1+1:0]  plength_addr_in_s, plength_addr_out_s, next_plength_addr_out_s;
reg [PACKET_SIZE_WIDTH-1 : 0]   memory_plength [2**PLENGTH_ADDR_WIDTH-1:0]; //if we assume 65 byte min sized packets at 512 bit axis


//assign addr_out_o = addr_out;

localparam queue_size = (2**ADDR_WIDTH) / MAX_DATA_CHUNK; //total number of spots in the queue is 

reg [ADDR_WIDTH-1:0]  addr_in, addr_in_old , new_available_mem_addr, old_available_addr, replace_addr_in; 
reg [ADDR_WIDTH-1:0] addr_out;

  reg signed [DATA_WIDTH-1:0]            memory_data   [(2**ADDR_WIDTH)-1:0];
  reg [KEEP_WIDTH-1:0]            memory_keep   [(2**ADDR_WIDTH)-1:0];
  reg                             memory_last   [(2**ADDR_WIDTH)-1:0];
  reg [FLOW_ID_SIZE-1:0]          memory_flow_id [(2**ADDR_WIDTH)-1:0];//[queue_size-1:0]; //BTCP
//reg [DATA_WIDTH-1:0]            memory_user   [(2**ADDR_WIDTH)-1:0];
  reg [DATA_WIDTH-1:0]            memory_ack    [(2**ADDR_WIDTH)-1:0];
  reg                             memory_ack_last [(2**ADDR_WIDTH)-1:0];     
  wire empty, full;


  localparam addr_queue = $clog2(queue_size);


//BTCP Registers
//reg [FLOW_ID_SIZE-1 :0] memory_flow_id [2**PLENGTH_ADDR_WIDTH-1:0]; //store the flow id of each packet in the queue -- Should be optimized
  reg [addr_queue:0] point_flow_tail [MAX_FLOW_ID-1:0]; //a register that points to the tail of every flow ID -- Should be optimized
  reg [addr_queue:0] point_flow_head [MAX_FLOW_ID-1:0]; //a register that points to the head of every flow ID -- Should be optimized
  reg [addr_queue-1:0] point_pkt_memory [MAX_FLOW_ID-1:0] [queue_size-1:0]; //a register to point at all the pkts in a out_meme_addr belonging to a flow id. It stores the index of out_mem_addr -- Should be optimized
//WHY (2**(ADDR_WIDTH-1))/MAX_DATA_CHUNK - we are combining 4 addresses chunks into one and therefore we only need max_addresses / max_data_chunk number of spaced to save the addresses of all the packets in the memory
  reg [FLOW_ID_SIZE-1:0] flow_id_in, flow_id_o, new_available_flow_id, new_absolute_flow_id;
//reg [ADDR_WIDTH-1:0] pkt_rank_queue [(2**(ADDR_WIDTH-1))/MAX_DATA_CHUNK:0]; //a register to store the ranking of all the packets in the queue based on their arrival or plen_addr_in of a pkt - Should be optimized
  reg [ADDR_WIDTH-1:0] available_mem_addr [queue_size-1:0]; //a register to hold the addresses of the empty memory spaces where the packet can be stores
  reg [ADDR_WIDTH-1:0] out_mem_addr [queue_size-1:0]; //a register to hold the addresses of the memory spaces from where the packet has to be sent out
//reg [(2**(ADDR_WIDTH-1))/MAX_DATA_CHUNK:0] pkts_per_flow [MAX_FLOW_ID-1:0];  // stores the number of packet present in the queue for each flow this can be eleminated if we apply circular substraction of point_flow_tail and point_flow_head

//reg [ADDR_WIDTH-1:0] num_pkts; //number of packets in the queue -- Modify the width
  reg valid_out_mem_addr [queue_size-1:0]; // a register to mark if the addr in out_mem_addr are valid or not. If they are dropped then they are not valid

  reg [addr_queue:0] write_ptr, append_out_mem_ptr; //these are the pointers to point at the available_mem and out_mem registers. available_mem_addr uses write_ptr and append_available_mem_ptr
  reg [addr_queue:0] read_ptr, append_available_mem_ptr;
  wire exceed_threshold;
  reg [addr_queue:0] curr_append_out_mem_ptr, curr_read_ptr; // these will hold the value for the append_out_mem_ptr for the current packet
wire [addr_queue-1:0] free_spots, num_pkts; 

/////AOI REGISTERS and WIRES///////
  reg [ADDR_WIDTH-1:0] priority_out_memory_addr [queue_size-1:0]; //register to store the out memory addresses for priority packets.
  reg Is_Priority[MAX_FLOW_ID-1:0]; //This is the reg which whose location is set high if that flow is currently being prioritised.
  reg [TS_WIDTH-1:0] AoI [MAX_FLOW_ID-1:0]; //This stores the per flow AoI of all the flows.
//reg Is_ACK [queue_size-1:0]; // a register to mark if the pkt in out_mem_addr is ACK or not. If it is high, then it is ack.
  reg [TS_WIDTH-1:0] time_now; //Reg to store the current time
  reg ACK; //bit to chec if the pkt is ACK
  reg set_AoI; //if high then reset AoI Threshold
  reg set_pkt_rate; //if high reset the out rate of the pkts from the queue
  reg reset_timer; // if reset timer is high.
  reg [TS_WIDTH-1:0] AoI_Threshold; //AoI threshold
  reg [23:0] PACKET_RATE;
  reg [6:0] dummy_m_axis;
  
  reg set_addr_out;
//reg [7:0] pkt_ts; //To store the timestamp in the packet
//assign ACK = s_axis_tdata_i_0[0];
  reg Is_ACK [queue_size-1:0]; // to notify if the pkt is ACK or not. 
  reg cal_aoi; //This is bit is set when the AoI for a certain flow has to be re calculated due to entry of a new packet. 
  reg [addr_queue:0] pri_write_ptr, pri_read_ptr; //Address pointers for priority out mem addr list
  reg skip_out_mem_addr [queue_size-1:0]; // a register to mark if the pkt is to be skipped in non priority output or not. If it is high, then it is skip.
  wire [15:0] total_remaining_pkts; //This is the total of all the remaining pkts in the  out_meme_addr including ACKs and to be skipped packets  [addr_queue-1:0]
  reg [seq_num_size-1:0] latest_seq_num [MAX_FLOW_ID-1:0]; // This stores newest seq number of a flow as seen by the switch.
  reg [31:0] active_flows; //This stores the value of active flows through the queue.
reg flows [MAX_FLOW_ID-1 : 0]; //This stores the list of all the flows which are currently active in the queue.


///////////////////  Multi cast ACK Registers //////////////////
reg [ADDR_WIDTH:0] ack_addr_in, ack_addr_out;  //to read and write into ACKs
wire ack_empty, ack_full;
assign ack_empty = (ack_addr_in == ack_addr_out);
assign ack_full =  (ack_addr_in[ADDR_WIDTH] != ack_addr_out[ADDR_WIDTH]) && (ack_addr_in[ADDR_WIDTH-1:0] == ack_addr_out[ADDR_WIDTH-1:0]); //when only the first bit differs, memory is full
reg [7:0] agg_count [ queue_size-1:0]; //Number of times a outgoing pkt has be aggregated

reg [103:0] user_metadata;
reg first_pkt_out; //to check if the first pkt has gone out yet or not.
assign total_remaining_pkts = ((append_out_mem_ptr >= read_ptr)?(append_out_mem_ptr - read_ptr) : (append_out_mem_ptr + queue_size - read_ptr));


assign empty = (append_available_mem_ptr == write_ptr);
assign full = (write_ptr[addr_queue] != append_available_mem_ptr[addr_queue]) && (write_ptr[addr_queue-1:0] == append_available_mem_ptr[addr_queue-1:0]); //when only the first bit differs, memory is full
assign free_spots = ((append_available_mem_ptr > write_ptr)?(append_available_mem_ptr - write_ptr) : (append_available_mem_ptr + queue_size - write_ptr));
assign num_pkts = queue_size - free_spots;
assign exceed_threshold = (append_available_mem_ptr == write_ptr) ? 0 : ((num_pkts > QUEUE_THRESHOLD)?(1) : (0));

assign s_axis_tready_o_0 = ~full; //TODO critical path?

  reg [PACKET_SIZE_WIDTH-1 : 0]   received_plength_s, new_received_plength_s;
  localparam KEEP_WIDTH_LOG = $clog2(KEEP_WIDTH);
  reg [KEEP_WIDTH_LOG:0]  num_rec_bytes_s;
  reg store_rec_bytes_s;
  reg store_data_s;
  reg revert_rec_packet;
  reg first_ichunk, last_ichunk, bizzare_drop, middle_ichunks;  //BTCP

  localparam wait_for_data_istate = 3'b000;
  localparam store_istate = 3'b001;
  localparam wait_bc_full_istate = 3'b010;
 
  localparam store_iack = 3'b011;
  localparam replace_absolute = 3'b100;
  
  localparam send_priority = 2'b11;
   localparam wait_for_data_ostate = 2'b00;
  localparam send_ostate = 2'b01;
  localparam wait_for_slave_ostate = 2'b10;
  reg [1:0] ostate;
  reg [1:0] next_ostate;
  reg send_next_data_s;
  reg send_no_data_s;
  reg first_ochunk;
  reg last_ochunk, invalid_opkt;
  reg [2:0] istate = wait_for_data_istate, next_istate = wait_for_data_istate;
  reg replace_absolute_pkt;
  wire replace_pkt;
  reg send_ack;
  localparam send_ack_ostate = 2'b11;

// Output rate control
  reg [31:0] packet_timer; // Timer to control packet rate
  wire packet_timer_expired = (packet_timer == 0);
    
//localparam CLOCKS_PER_PACKET = CLOCK_FREQ_HZ / PACKET_RATE;

always @(posedge clk_i) begin
    if (~resetn_i) begin
        packet_timer <= 8;//(CLOCK_FREQ_HZ + PACKET_RATE - 1) / PACKET_RATE > 1 ? (CLOCK_FREQ_HZ + PACKET_RATE - 1) / PACKET_RATE : 1;  // Initialize to count for the first packet
    end else if (packet_timer_expired) begin
        packet_timer <= 8;//(CLOCK_FREQ_HZ + PACKET_RATE - 1) / PACKET_RATE > 1 ? (CLOCK_FREQ_HZ + PACKET_RATE - 1) / PACKET_RATE : 1;  // Reset timer after each packet transmission
    end else begin
        packet_timer <= packet_timer - 1;  // Count down when sending data
    end
end


assign replace_pkt = ((point_flow_head[s_axis_tuser_i_0] != point_flow_tail[s_axis_tuser_i_0]) && ((packet_timer_expired)?(point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]] != addr_out):(1)) && s_axis_tlast_i_0 !=1 && ACK == 0 && ((ostate == send_ostate)?(s_axis_tuser_i_0 != memory_flow_id[out_mem_addr[read_ptr[addr_queue-1:0]-1]]):(1)));



// AoI threshold exceeded. Identify if the flow exceedes the AoI threshold


        //create a generate block which goes through all the AoIs which are not already in Is_Priority list and compares it with threshold.
        // exceeded then it marks the flow id as to be pushed to priority.




//What if I do not copy the non priority addr to priority but rather play with the pointers. I move the addresse to the priority queue and mark the places (like valid_out_mem_add) in a reg which will tell the non_priority queue to skip it.


//Input
//When the pkt comes in, we check if the pkt is ACK, if it is ack then we store it in the non-priority queue.
//If the pkt is not ACK, then we check if the flow ID of the pkt is in Is_Priority list or not. 
    //If yes, then we replace it in the priority out_addr
    //If no, then we check if the pkt is present in non-priority queue and then replace it in queue and mark some reg to reduce the AoI.
    //Else if the pkt is not present even in non-priority queue, then push it to the end of the queue and reduce the AoI.

    // We can have regester which marks the flow ID whose AoI has to be updated this cycl. This cannot be more than one as atmost there can be one new pkt in the queue per clk cycle.

//Output
//When a pktshoudl go out, check if the priority list is not empty. If yes, the push the packet from priority list and remove the flow id from priority list.
// If the priority list is empty, then check non priority addresses and push them out.
//When moving through the non priority list, if the is priority marked then go to next address, 


//Input:
always @(*) begin
    new_received_plength_s = 0;
    next_istate = wait_for_data_istate;
    store_rec_bytes_s = 1'b0;
    store_data_s = 1'b0;
    revert_rec_packet = 1'b0;
    first_ichunk = 1'b0; // Indicates if this is the first chunk of the packet or not
    last_ichunk = 1'b0; //  Indicates if this is the last chunk of the packet or not
    bizzare_drop = 1'b0; // Indicates if the drop processing is happening or not
    middle_ichunks = 1'b0; // Indicates if this is the middle chunks of the packet
    //replace_absolute_pkt = 1'b0; //Indicates if the incomming pkt should replace exisiting absolute pkt or not 
    cal_aoi = 1'b0;    
    reset_timer = 1'b0;
    ACK = 0;
    set_AoI = 1'b0;
    set_pkt_rate = 1'b0;
    case (istate)
    
        wait_for_data_istate: begin
            if(s_axis_tvalid_i_0) begin
                ACK = s_axis_tdata_i_0[342];
                set_AoI = s_axis_tdata_i_0[339];
                set_pkt_rate = s_axis_tdata_i_0[338];
                
                if(full) begin                                                     //full should only be in wait_for_data_istate as 4 chunks are fixed for every packet
                    next_istate = wait_bc_full_istate;
                
                end else if (s_axis_tdata_i_0[343]) begin //check if reset_timer is high to reset the time_now
                    reset_timer = 1'b1;
                    next_istate = wait_for_data_istate;
                end else begin
                    //next_istate = store_istate;
                    new_received_plength_s =  num_rec_bytes_s;
                    store_data_s = 1'b1;
                    first_ichunk = 1'b1;
                    if (replace_pkt) begin
                        next_istate = replace_absolute;
                    end
                    else if (s_axis_tdata_i_0[342]) begin
                        next_istate = store_iack;
                    end
    
                    else if(s_axis_tlast_i_0) begin
                    	next_istate = wait_for_data_istate;
                    	store_rec_bytes_s = 1'b1;
                    	last_ichunk = 1'b1;
                        cal_aoi = 1'b1;
                        first_ichunk = 1'b0;
                    	middle_ichunks = 1'b0;
                    	//if (replace_pkt) begin
                        //replace_absolute_pkt = 1'b1;
                        //end
                        
                    end
                    else begin
                        next_istate = store_istate;
                    end
                end
	       end
	  end
	
	   replace_absolute: begin
	       next_istate = replace_absolute;
	       
	       first_ichunk = 1'b0;
	       
	       if(s_axis_tvalid_i_0) begin
	           middle_ichunks = 1'b1;
	           store_data_s = 1'b1;
	           next_istate = replace_absolute;
	           
	           if(s_axis_tlast_i_0) begin
	               next_istate = wait_for_data_istate;
	               store_rec_bytes_s = 1'b1;
	               last_ichunk = 1'b1;
	               middle_ichunks = 1'b0;
	           end
	        end
	        
       end
	           

       store_iack: begin  //State when ACK is being stored
            ACK = 1;
            next_istate = store_iack;
            first_ichunk = 1'b0;
            if(s_axis_tvalid_i_0) begin 
                middle_ichunks = 1'b1;
                store_data_s = 1'b1;
                //new_received_plength_s = received_plength_s + num_rec_bytes_s;

                if(s_axis_tlast_i_0) begin
                    next_istate = wait_for_data_istate;
                    store_rec_bytes_s = 1'b1;
                    last_ichunk = 1'b1;
                    middle_ichunks = 1'b0;
                end

            end
           
       end

       store_istate: begin
            next_istate = store_istate;
            new_received_plength_s = received_plength_s;
            first_ichunk = 1'b0; //BTCP
            
            if(s_axis_tvalid_i_0) begin
            	middle_ichunks = 1'b1;
                store_data_s = 1'b1;
                
                if(s_axis_tlast_i_0) begin
                    next_istate = wait_for_data_istate;
                    store_rec_bytes_s = 1'b1;
                    last_ichunk = 1'b1;
                    middle_ichunks = 1'b0;
                    
                end
            end
            
            
            
        end
        
        wait_bc_full_istate: begin
            next_istate = wait_bc_full_istate;  //if full wait until the incomming pkt is out and atleast one pkt from the queue is out (to ensure that the queue is not full anymore)
            first_ichunk = 1'b0; //BTCP
            
                if(s_axis_tlast_i_0 && s_axis_tvalid_i_0) begin //only when the current incomming pkt which is being dropped reaches last  frame change got to ait_for_data_istate 
                    next_istate = wait_for_data_istate;
                    last_ichunk = 1'b1;
                    
                end
        end
    endcase
end             

integer n;
genvar k;
integer m;



//Enqueue Process
  reg absolute_pkt; //set '1' if there is a absolute pkt which has been unvalidated during input of new pkt
  reg new_ts_update; //set to '1' a new packet has entered the queue and the AoI has to be updated.
  reg [TS_WIDTH-1:0] new_ts;
  reg [FLOW_ID_SIZE:0] new_ts_flow_id;
  reg [seq_num_size-1:0] new_ts_seq_num;

always @(posedge clk_i) begin
    if(~resetn_i) begin
        istate <= wait_for_data_istate;
        addr_in  <= 0;
        addr_in_old <= 0;
        plength_addr_in_s <= 0;
        received_plength_s <= 0;
        write_ptr <= {(addr_queue+1){1'b0}};
        ack_addr_in <= 0;
        append_out_mem_ptr <= {(addr_queue+1){1'b0}};
        
        curr_append_out_mem_ptr <= 0;
        curr_read_ptr <= 0;
        old_available_addr <= 1; //I assume that old_available_addr is never one except when it is reset
        new_available_mem_addr <= 1; //I assume that old_available_addr is never one except when it is reset <= 1; //I assume that old_available_addr is never one except when it is reset
        new_absolute_flow_id <= 0;
        
        replace_absolute_pkt <= 1'b0;	
        replace_addr_in <= 1'b0;
        new_ts_update <= 1'b0;	       
        AoI_Threshold <= 10;
        PACKET_RATE <= 15;       
        dummy_m_axis <= 0; 
        active_flows <= 0;
        time_now <= 0;

        
        new_ts <= 0;
        new_ts_flow_id <= 0;
        new_ts_seq_num <= 0;
        flow_id_in <= 0;
        
        new_available_flow_id <= 0; 
        
        for (n = 0; n < queue_size; n = n + 1) begin
            out_mem_addr[n] <= {ADDR_WIDTH{1'b0}};
            priority_out_memory_addr[n] <= {ADDR_WIDTH{1'b0}};
            Is_ACK[n] <= 1'b0;
            agg_count[n] <= 1'b0;
            
            for (m=0; m<MAX_FLOW_ID; m=m+1) begin
        	   point_pkt_memory[m][n] <= {addr_queue{1'b0}};
               
        	end
                        
        end
        
        for (n = 0; n < MAX_FLOW_ID; n = n+1) begin
            point_flow_tail[n] <= {(addr_queue+1){1'b0}};
        end 
        
    end else begin
        istate <= next_istate;
        time_now <= time_now + 1; //increment timer of the clock every clock cycle
        received_plength_s <= new_received_plength_s;

        if(store_data_s && replace_pkt == 1 || istate == replace_absolute) begin   
            
            if(first_ichunk) begin
        	   //memory_data[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]][447:0] <= s_axis_tdata_i_0[447:0];//{((memory_data[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]][511:504] + s_axis_tdata_i_0[511:504])/2),s_axis_tdata_i_0[503:0]};
               memory_data[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]][479:448] <= ((memory_data[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]][479:448] + s_axis_tdata_i_0[479:448])/2);
               memory_data[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]][511:480] <= ((memory_data[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]][511:480] + s_axis_tdata_i_0[511:480])/2);
               memory_keep[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]] <= s_axis_tkeep_i_0;
               memory_last[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]] <= s_axis_tlast_i_0;
               memory_flow_id[out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]]] <= s_axis_tuser_i_0;
               replace_addr_in <= out_mem_addr[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]] + 1;

               memory_ack[ack_addr_in[ADDR_WIDTH-1:0]][341:0] <= s_axis_tdata_i_0[341:0];  //If replaced, write the first frame in memory_ack
               memory_ack[ack_addr_in[ADDR_WIDTH-1:0]][342] <= 1'b1;                       // To set ACK bit in metdata high to support P4_2 processing
               memory_ack[ack_addr_in[ADDR_WIDTH-1:0]][DATA_WIDTH-1:343] <= s_axis_tdata_i_0[DATA_WIDTH-1:343]; 
               memory_ack_last[ack_addr_in[ADDR_WIDTH-1:0]] <= 1'b1;
               
               agg_count[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]] <= agg_count[point_pkt_memory[s_axis_tuser_i_0][point_flow_head[s_axis_tuser_i_0]]] + 1;  //increment the agg count when the packet is aggregated
               ack_addr_in <= ack_addr_in + 1;  //increment ack_addr_in for next ack.
                if (s_axis_tdata_i_0[341:340] == 2'b11) begin  // check if the pkt is the end of the active flow
                    active_flows <= active_flows - 32'b1;
                   
                end
                
                if (set_AoI) begin
                    AoI_Threshold <= {s_axis_tdata_i_0[415:408], s_axis_tdata_i_0[423:416], s_axis_tdata_i_0[431:424], s_axis_tdata_i_0[439:432], s_axis_tdata_i_0[447:440]};
                end
                
                if (set_pkt_rate) begin
                    PACKET_RATE <= {s_axis_tdata_i_0[455:448], s_axis_tdata_i_0[463:456], s_axis_tdata_i_0[471:464]};
                end
            end
            
            else if (middle_ichunks) begin
               memory_data[replace_addr_in][31:0] <= (memory_data[replace_addr_in][31:0] + s_axis_tdata_i_0[31:0])/2;
               memory_data[replace_addr_in][63:32] <= (memory_data[replace_addr_in][63:32] + s_axis_tdata_i_0[63:32])/2;
               memory_data[replace_addr_in][95:64] <= (memory_data[replace_addr_in][95:64] + s_axis_tdata_i_0[95:64])/2;
               memory_data[replace_addr_in][127:96] <= (memory_data[replace_addr_in][127:96] + s_axis_tdata_i_0[127:96])/2;
               memory_data[replace_addr_in][159:128] <= (memory_data[replace_addr_in][159:128] + s_axis_tdata_i_0[159:128])/2;
               memory_data[replace_addr_in][191:160] <= (memory_data[replace_addr_in][191:160] + s_axis_tdata_i_0[191:160])/2;
               memory_data[replace_addr_in][223:192] <= (memory_data[replace_addr_in][223:192] + s_axis_tdata_i_0[223:192])/2;
               memory_data[replace_addr_in][255:224] <= (memory_data[replace_addr_in][255:224] + s_axis_tdata_i_0[255:224])/2;
               memory_data[replace_addr_in][287:256] <= (memory_data[replace_addr_in][287:256] + s_axis_tdata_i_0[287:256])/2;
               memory_data[replace_addr_in][319:288] <= (memory_data[replace_addr_in][319:288] + s_axis_tdata_i_0[319:288])/2;
               memory_data[replace_addr_in][351:320] <= (memory_data[replace_addr_in][351:320] + s_axis_tdata_i_0[351:320])/2;
               memory_data[replace_addr_in][383:352] <= (memory_data[replace_addr_in][383:352] + s_axis_tdata_i_0[383:352])/2;
               memory_data[replace_addr_in][415:384] <= (memory_data[replace_addr_in][415:384] + s_axis_tdata_i_0[415:384])/2;
               memory_data[replace_addr_in][447:416] <= (memory_data[replace_addr_in][447:416] + s_axis_tdata_i_0[447:416])/2;
               memory_data[replace_addr_in][479:448] <= (memory_data[replace_addr_in][479:448] + s_axis_tdata_i_0[479:448])/2;
               memory_data[replace_addr_in][511:480] <= (memory_data[replace_addr_in][511:480] + s_axis_tdata_i_0[511:480])/2;
           
               memory_keep[replace_addr_in] <= s_axis_tkeep_i_0;
               memory_last[replace_addr_in] <= s_axis_tlast_i_0;
               memory_flow_id[replace_addr_in] <= s_axis_tuser_i_0;
               replace_addr_in <= replace_addr_in + 1;
               
            end
            else if (last_ichunk) begin
               memory_data[replace_addr_in][31:0] <= (memory_data[replace_addr_in][31:0] + s_axis_tdata_i_0[31:0])/2;
               memory_data[replace_addr_in][63:32] <= (memory_data[replace_addr_in][63:32] + s_axis_tdata_i_0[63:32])/2;
               memory_data[replace_addr_in][95:64] <= (memory_data[replace_addr_in][95:64] + s_axis_tdata_i_0[95:64])/2;
               memory_data[replace_addr_in][127:96] <= (memory_data[replace_addr_in][127:96] + s_axis_tdata_i_0[127:96])/2;
               memory_data[replace_addr_in][159:128] <= (memory_data[replace_addr_in][159:128] + s_axis_tdata_i_0[159:128])/2;
               memory_data[replace_addr_in][191:160] <= (memory_data[replace_addr_in][191:160] + s_axis_tdata_i_0[191:160])/2;
               memory_data[replace_addr_in][223:192] <= (memory_data[replace_addr_in][223:192] + s_axis_tdata_i_0[223:192])/2;
               memory_data[replace_addr_in][255:224] <= (memory_data[replace_addr_in][255:224] + s_axis_tdata_i_0[255:224])/2;
               //memory_data[replace_addr_in][511: <= s_axis_tdata_i_0;
               memory_keep[replace_addr_in] <= s_axis_tkeep_i_0;
               memory_last[replace_addr_in] <= s_axis_tlast_i_0;
               memory_flow_id[replace_addr_in] <= s_axis_tuser_i_0;

            end
            
            
         end
         else if ((store_data_s && ACK == 1) || (istate == store_iack)) begin  //this should be executes if it is the first chunk of the ack when ACK is high or when the state is store_iack
            memory_data[addr_in] <= s_axis_tdata_i_0;
            memory_keep[addr_in] <= s_axis_tkeep_i_0;
            memory_last[addr_in] <= s_axis_tlast_i_0;
            memory_flow_id[addr_in] <= s_axis_tuser_i_0;                 // When we store ACk we do not modify the point_flow, head, tail and memory.
            //new_ts_update <= 1'b0; //set low to re calculate the AoI. I also assume that timestamp is availabe in last chunk of the packet.
            if (first_ichunk) begin
                write_ptr <= write_ptr + 1;
        		curr_append_out_mem_ptr <= append_out_mem_ptr[addr_queue-1:0];
        		out_mem_addr[append_out_mem_ptr[addr_queue-1:0]] <= addr_in; //To add the addr from which the packet has to sent out
        		append_out_mem_ptr <= append_out_mem_ptr + 1;
        		addr_in_old <= addr_in; //to store the first add_in to revert back when the queue is full
        		valid_out_mem_addr[append_out_mem_ptr[addr_queue-1:0]] <= 0; // 0 is valid and 1 is invalid
                if (addr_in == 0) begin
        			//memory_flow_id[addr_in] <= s_axis_tuser_i_0;
        			flow_id_in <= s_axis_tuser_i_0;
        		end else begin
        			//memory_flow_id[addr_in/MAX_DATA_CHUNK] <= s_axis_tuser_i_0; //We have figure this out
        			flow_id_in <= s_axis_tuser_i_0;
        		end
                addr_in <= addr_in + 1;
                Is_ACK[append_out_mem_ptr[addr_queue-1:0]] <= 1; //set the addr_in of the first chunk high to mark the pkt stored in memory as ACK

            end 
            else if (middle_ichunks) begin
        		addr_in <= addr_in + 1;

            end 
            else if(last_ichunk) begin
               	addr_in <= available_mem_addr[write_ptr[addr_queue-1:0]];
            end
         end

         else if (store_data_s) begin   //If the pkt is normal pkt without replace_abosolute_pkt then store it in non_priority list
         
            memory_data[addr_in] <= s_axis_tdata_i_0;
            memory_keep[addr_in] <= s_axis_tkeep_i_0;
            memory_last[addr_in] <= s_axis_tlast_i_0;
            memory_flow_id[addr_in] <= s_axis_tuser_i_0;
            
                 
        	if (first_ichunk) begin
        		//num_pkts <= num_pkts + 1;
        		write_ptr <= write_ptr + 1;
        		curr_append_out_mem_ptr <= append_out_mem_ptr[addr_queue-1:0];
        		out_mem_addr[append_out_mem_ptr[addr_queue-1:0]] <= addr_in; //To add the addr from which the packet has to sent out

        		append_out_mem_ptr <= append_out_mem_ptr + 1;
        		flow_id_in <= s_axis_tuser_i_0;
        		
                addr_in <= addr_in + 1;
                Is_ACK[append_out_mem_ptr[addr_queue-1:0]] <= 0; //Set the pkt as not ack
                agg_count[point_pkt_memory[memory_flow_id[addr_out]][point_flow_head[memory_flow_id[addr_out]]]] <= 8'b0;  //First time a cluster or flow enters the queue before aggregation
                if (s_axis_tdata_i_0[341:340] == 2'b01 || s_axis_tdata_i_0[341:340] == 2'b10) begin // check if the pkt is the start of the new active flow
                    active_flows <= active_flows + 32'b1;
                    flows[s_axis_tuser_i_0] <= 1;
                end
                
                if (s_axis_tdata_i_0[341:340] == 2'b11) begin  // check if the pkt is the end of the active flow
                    active_flows <= active_flows - 32'b1;
                    //flows[s_axis_tuser_i_0] <= 0;
                end
                
                if (set_AoI) begin
                    AoI_Threshold <= {s_axis_tdata_i_0[415:408], s_axis_tdata_i_0[423:416], s_axis_tdata_i_0[431:424], s_axis_tdata_i_0[439:432], s_axis_tdata_i_0[447:440]};
                end
                
                if (set_pkt_rate) begin
                    PACKET_RATE <= {s_axis_tdata_i_0[455:448], s_axis_tdata_i_0[463:456], s_axis_tdata_i_0[471:464]};
                end   		
        	end else if (middle_ichunks) begin
        		addr_in <= addr_in + 1;
               
            end else if(last_ichunk) begin
               	addr_in <= available_mem_addr[write_ptr[addr_queue-1:0]];
               	
               	point_flow_tail[flow_id_in] <= point_flow_tail[flow_id_in] + 1;
               	
               	point_pkt_memory[flow_id_in][point_flow_tail[flow_id_in]] <= curr_append_out_mem_ptr;   //to store the pointer of the address location of the packet
        end


        if (reset_timer) begin
              //If the bit reset_clock is set then time_now should go to one
        	time_now <= 0;
        end

        
    end
end
end


//output:



//Output:
always @(*) begin
    next_ostate = wait_for_data_ostate;
    next_plength_addr_out_s = plength_addr_out_s;
    send_next_data_s = 1'b0;
    send_no_data_s = 1'b0;
    first_ochunk = 1'b0;
    last_ochunk = 1'b0;
    send_ack = 1'b0;
    case (ostate)
    	wait_for_data_ostate: begin
    		if(packet_timer_expired && total_remaining_pkts > 0) begin  //we might have to change the not empty signal.  ~empty && packet_timer_expired && num_pkts > 0
                if (set_addr_out) begin
                    next_ostate = wait_for_data_ostate;
                    send_next_data_s = 1'b0;
                    first_ochunk = 1'b0;
                    //send_no_data_s = 1'b1; //think if this is correct
                end else begin
                    if (first_pkt_out) begin
                        next_ostate = send_ostate;
                    end
                    else begin
    			        next_ostate = send_ostate; //to send non priority packets
                    end
    			    send_next_data_s = 1'b1;
    			    send_no_data_s = 1'b0;
    			    first_ochunk = 1'b1;
                end
    		end
    		
    		if (ack_empty != 1) begin
                next_ostate = wait_for_data_ostate;//send_ack_ostate;
                send_ack = 1'b1;
            end
    	end

                
    	
    	send_ostate: begin
    		if(m_axis_tlast_o_0 && m_axis_tready_i_0) begin   //sent last data
    			next_ostate = wait_for_data_ostate;
    			//next_plength_addr_out_s = plength_addr_out_s + 1;
    			send_no_data_s = 1'b1;
    			last_ochunk = 1'b1;

    		
            end else begin
                if(m_axis_tready_i_0) begin //send normal data
            	   next_ostate = send_ostate;
                   send_next_data_s = 1'b1;
                end else begin //slave can not receive data
                    next_ostate = send_ostate; //I have modified this from wait_for_slave_ostate
                    send_next_data_s = 1'b0;
                	
            	end
            end
        end

        send_ack_ostate: begin 
            if(m_axis_tlast_o_0) begin
                next_ostate = wait_for_data_ostate;
                send_no_data_s = 1'b1;
            end
        end

        wait_for_slave_ostate: begin
            next_ostate = wait_for_slave_ostate;
            if(m_axis_tready_i_0) begin
                if(m_axis_tlast_o_0) begin
                    next_ostate = wait_for_data_ostate;
                    send_no_data_s = 1'b1;
                     //TODO to be checked
                end else begin //normal continue sending
                    next_ostate = wait_for_data_ostate;
                    send_next_data_s = 1'b0;
                end
            end
        end
    endcase    
end


//Dequeue Process
integer i;
always @(posedge clk_i) begin
    if(~resetn_i) begin
        ostate <= wait_for_data_ostate;
        addr_out <= 0;
        ack_addr_out <= 0;
        set_addr_out <= 0;
        plength_addr_out_s <= 0;
        m_axis_tdata_o_0   <= 'bx;
        m_axis_tkeep_o_0   <= 0;
        m_axis_tlast_o_0   <= 0;
        m_axis_tvalid_o_0  <= 0;
        absolute_pkt <= 0;
        invalid_opkt <= 1'b0;
        pri_read_ptr <= {(addr_queue+1){1'b0}};
        pri_write_ptr <= {(addr_queue+1){1'b0}};
        first_pkt_out <= 1;
        read_ptr <= {(addr_queue+1){1'b0}};
        append_available_mem_ptr <= {(addr_queue+1){1'b0}};
        flow_id_o <= 0;
        user_metadata <= 0;
        available_mem_addr[0] <= 0;
        available_mem_addr[1] <= 4;
        available_mem_addr[2] <= 8;
        available_mem_addr[3] <= 12;
        available_mem_addr[4] <= 16;
        available_mem_addr[5] <= 20;
        available_mem_addr[6] <= 24;
        available_mem_addr[7] <= 28;
        available_mem_addr[8] <= 32;
        available_mem_addr[9] <= 36;
        available_mem_addr[10] <= 40;
        available_mem_addr[11] <= 44;
        available_mem_addr[12] <= 48;
        available_mem_addr[13] <= 52;
        available_mem_addr[14] <= 56;
        available_mem_addr[15] <= 60;
        for (i=0; i< MAX_FLOW_ID; i=i+1) begin
            point_flow_head[i] <= {(addr_queue+1){1'b0}}; // Reset to zero
        end
        
    end else begin
        ostate <= next_ostate;
        if (absolute_pkt == 1) begin
            point_flow_head[new_absolute_flow_id] <= point_flow_head[new_absolute_flow_id] + 1;
            absolute_pkt <= 1'b0;
         end
        
// Check if we need to send the next chunk of data. We should have an if else for set_addr_out and everything else. When set_addr_out is high, we chek if priority or non priority has a pkact and num of pkts is > 0 (check if num_pkt is caclulated correctly as we have replacing and priority). 
        //Then based on it we either update addr_out and set set_addr_out to zero or keep it one and not process any further as. We have remember that set_addr_out was set as there was no pkt in the queue. So, we do not have to modify the states. We just need to check when set_addr_out is high, if any queues have 
        //pkt and num_pkt is greater than zero.

        if (set_addr_out == 1) begin
            if (total_remaining_pkts >= 1) begin  //pri_empty && ~empty && num_pkts > 0
                set_addr_out <= 0;
                addr_out <= out_mem_addr[read_ptr[addr_queue-1:0]];
            end else begin
                //addr_out <= out_mem_addr[read_ptr[addr_queue-1:0]];
                set_addr_out <= 1;
            end
        end 
        else begin

            if (send_next_data_s) begin
                if (first_ochunk) begin
                        flow_id_o <= memory_flow_id[addr_out];
                        available_mem_addr[append_available_mem_ptr[addr_queue-1:0]] <= addr_out; //change the pointer
                        append_available_mem_ptr <= append_available_mem_ptr + 1;
                        if (Is_ACK[read_ptr[addr_queue-1:0]] == 0) begin
                            point_flow_head[memory_flow_id[addr_out]] <= point_flow_head[memory_flow_id[addr_out]] + 1;
                        end

                        
                        
                        m_axis_tdata_o_0 <= memory_data[addr_out];
                        m_axis_tkeep_o_0 <= memory_keep[addr_out];
                        m_axis_tlast_o_0 <= memory_last[addr_out];
                        m_axis_tuser_o_0 <= {time_now,active_flows,total_remaining_pkts, agg_count[point_pkt_memory[memory_flow_id[addr_out]][point_flow_head[memory_flow_id[addr_out]]]], 8'b0};//{read_ptr,addr_out,write_ptr,addr_in,memory_flow_id[addr_out],set_addr_out,point_flow_head[memory_flow_id[addr_out]], point_flow_tail[memory_flow_id[addr_out]], append_out_mem_ptr, append_available_mem_ptr,istate,next_istate,ostate,next_ostate,replace_pkt,queue_size[5:0],addr_queue[5:0],empty,full,total_remaining_pkts[11:0]};//{time_now,active_flows,total_remaining_pkts}; //total_remaining_pkts[7:0],total_remaining_pkts[15:8],active_flows[7:0], active_flows[15:8], active_flows[23:16], active_flows[31:24], time_now[7:0], time_now[15:8], time_now[23:16], time_now[31:24], time_now[39:0] };//memory_flow_id[addr_out];
                        user_metadata <= {time_now,active_flows,total_remaining_pkts, agg_count[point_pkt_memory[memory_flow_id[addr_out]][point_flow_head[memory_flow_id[addr_out]]]], 8'b0};//{read_ptr,addr_out,write_ptr,addr_in,memory_flow_id[addr_out],set_addr_out,point_flow_head[memory_flow_id[addr_out]], point_flow_tail[memory_flow_id[addr_out]], append_out_mem_ptr, append_available_mem_ptr,istate,next_istate,ostate,next_ostate,replace_pkt,queue_size[5:0],addr_queue[5:0],empty,full,total_remaining_pkts[11:0]};//{time_now,active_flows,total_remaining_pkts}; //{total_remaining_pkts[7:0],total_remaining_pkts[15:8],active_flows[7:0], active_flows[15:8], active_flows[23:16], active_flows[31:24], time_now[7:0], time_now[15:8], time_now[23:16], time_now[31:24], time_now[39:0] };
                        m_axis_tvalid_o_0 <= 1'b1;
                        m_axis_tuser_valid_o_0 <= 1'b1;
                         read_ptr <= read_ptr + 1;
                         addr_out <= addr_out + 1;
                        
                end
                else begin
                    m_axis_tdata_o_0 <= memory_data[addr_out];
                    m_axis_tkeep_o_0 <= memory_keep[addr_out];
                    m_axis_tlast_o_0 <= memory_last[addr_out];
                    m_axis_tuser_o_0 <= user_metadata; //{active_flows, time_now, total_remaining_pkts, dummy_m_axis};//memory_flow_id[addr_out];
                    m_axis_tvalid_o_0 <= 1'b1;
                    m_axis_tuser_valid_o_0 <= 1'b1;
                    if (memory_last[addr_out]) begin
                        if (total_remaining_pkts > 0) begin  // greater than 0 because read_ptr is  incremented which will have already affected total_remaining_pkts
                            addr_out <= out_mem_addr[read_ptr[addr_queue-1:0]];
                            set_addr_out <= 0;
                        end else begin
                            set_addr_out <= 1;
                        end
                    end 
                    else begin
                        addr_out <= addr_out + 1;
                    end
                end
            end
            if (send_no_data_s) begin
                m_axis_tlast_o_0   <= 0;
                m_axis_tvalid_o_0 <= 1'b0;
                m_axis_tuser_valid_o_0 <= 1'b0;
            end

            if(send_ack) begin
                m_axis_tdata_o_0 <= memory_ack[ack_addr_out[ADDR_WIDTH-1:0]];
                m_axis_tkeep_o_0 <= {DATA_WIDTH{1'b1}};
                m_axis_tlast_o_0 <= 1'b1;
                m_axis_tuser_o_0 <= {88'b0, 8'b1}; //The last 8 bits are set to inform p4_2 that the packet is multicast group which has to be sent back.
                m_axis_tvalid_o_0 <= 1'b1;
                m_axis_tuser_valid_o_0 <= 1'b1;

                ack_addr_out <= ack_addr_out + 1;
            end
        end
    end
end
    

    

endmodule