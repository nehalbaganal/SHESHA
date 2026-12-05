`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/26/2024 01:44:41 PM
// Design Name: 
// Module Name: testbench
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
// extending Shesha in academic research.
//////////////////////////////////////////////////////////////////////////////////


module sheshae_debug_testbench;

  // Parameters
    parameter ADDR_WIDTH = 6;
    parameter DATA_WIDTH = 512;
    parameter PACKET_SIZE_WIDTH = 11;
    parameter KEEP_WIDTH = DATA_WIDTH / 8;
    parameter FLOW_ID_SIZE = 8;
    parameter TS_WIDTH = 40;

    // Clock and Reset
    reg clk_i;
    reg resetn_i;

    // DUT I/O signals
    wire s_axis_tready_o_0;
    reg s_axis_tvalid_i_0;
    reg [DATA_WIDTH-1:0] s_axis_tdata_i_0;
    reg [KEEP_WIDTH-1:0] s_axis_tkeep_i_0;
    reg s_axis_tlast_i_0;
    reg [FLOW_ID_SIZE-1:0] s_axis_tuser_i_0;

    reg m_axis_tready_i_0;
    wire [DATA_WIDTH-1:0] m_axis_tdata_o_0;
    wire [KEEP_WIDTH-1:0] m_axis_tkeep_o_0;
    wire m_axis_tlast_o_0;
    wire m_axis_tvalid_o_0;

    wire [PACKET_SIZE_WIDTH-1:0] m_packet_length_o;
    wire [103:0] m_axis_tuser_o_0;

    
    
    // Packet Fields
    reg [47:0] pkt_dst_mac;        // Destination MAC [511:464]
    reg [47:0] pkt_src_mac;        // Source MAC      [463:416]
    reg [15:0] pkt_ethertype;      // Ethertype       [415:400]
    reg [71:0] pkt_ipv4_rest_1;      // IPv4 header     [399:304]
    reg [7:0]  protocol;
    reg [15:0] pkt_ipv4_rest_2;
    reg [31:0] pkt_src_ip;         // Source IP       [303:272]
    reg [31:0] pkt_dst_ip;         // Destination IP  [271:240]
    reg [15:0] pkt_src_port;       // Source Port     [239:224]
    reg [15:0] pkt_dst_port;       // Destination Port [223:208]
    reg [15:0] pkt_udp_length;     // UDP length      [207:192]
    reg [15:0] pkt_udp_checksum;   // UDP checksum    [191:176]
    reg reset_AoI;
    reg ACK;                       // ACK flag        [175]
    reg [1:0] flow_status;         // Flow Status     [174:173]
    reg set_aoi_threshold;         // AoI threshold   [172]
    reg set_pkt_rate;              // Packet Rate     [171]
    reg [1:0] dummy_filler;        // juts to make the byte size [336:337]
    reg [23:0] pkt_seq_num;        // Sequence Number [170:147]
    reg [39:0] gen_timestamp;      // Timestamp       [146:111]
    reg [39:0] AoI_Threshold;      // AoI Threshold   [110:75]
    reg [23:0] pkt_rate;           // Packet Rate     [74:57]
    reg [39:0] pkt_payload;        // Payload         [56:0]

    reg [511:0] data;
    reg [511:0] frame_payload;


    // Instantiate the DUT
    shesha_agg #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .PACKET_SIZE_WIDTH(PACKET_SIZE_WIDTH),
        .KEEP_WIDTH(KEEP_WIDTH),
        .FLOW_ID_SIZE(FLOW_ID_SIZE),
        .TS_WIDTH(TS_WIDTH)
    ) dut (
        .clk_i(clk_i),
        .resetn_i(resetn_i),
        .s_axis_tready_o_0(s_axis_tready_o_0),
        .s_axis_tvalid_i_0(s_axis_tvalid_i_0),
        .s_axis_tdata_i_0(s_axis_tdata_i_0),
        .s_axis_tkeep_i_0(s_axis_tkeep_i_0),
        .s_axis_tlast_i_0(s_axis_tlast_i_0),
        .s_axis_tuser_i_0(s_axis_tuser_i_0),
        .m_axis_tready_i_0(m_axis_tready_i_0),
        .m_axis_tdata_o_0(m_axis_tdata_o_0),
        .m_axis_tkeep_o_0(m_axis_tkeep_o_0),
        .m_axis_tlast_o_0(m_axis_tlast_o_0),
        .m_axis_tvalid_o_0(m_axis_tvalid_o_0),
        
        .m_axis_tuser_o_0(m_axis_tuser_o_0)
        
    );
    
    
    // Clock generation (100 MHz clock - 10 ns period)
    always begin
        #5 clk_i = ~clk_i;
    end
    
    // Initialize Packet
    task create_default_first_pkt_frame;
        begin
            pkt_dst_mac = 48'hFFFFFFFFFFFF;
            pkt_src_mac = 48'h123456789ABC;
            pkt_ethertype = 16'h0800; // IPv4
            pkt_ipv4_rest_1 = 72'hFFFFFFFFFFFFFFFFFF;
            protocol = 8'h11;
            pkt_ipv4_rest_2 = 16'hFFFF;
            pkt_src_ip = 32'hC0A80001; // 192.168.0.1
            pkt_dst_ip = 32'hC0A80002; // 192.168.0.2
            pkt_src_port = 16'h1234;
            pkt_dst_port = 16'h5678;
            pkt_udp_length = 16'h001C;
            pkt_udp_checksum = 16'h0000;
            reset_AoI = 1'b0;
            ACK = 1'b0;
            flow_status = 2'b00;
            set_aoi_threshold = 1'b0;
            set_pkt_rate = 1'b0;
            dummy_filler = 2'b00;
            pkt_seq_num = 24'h000001;
            gen_timestamp = 40'h0000000001;
            AoI_Threshold = 40'h0000000000;
            pkt_rate = 24'h00;
            pkt_payload = 40'hEEDEAD1111;
        end
    endtask
    
    task create_default_pkt_frame;
        begin
            frame_payload = 511'hFF;
        end
    endtask
    
    // Serialize Packet
    task serialize_first_pkt_frame(output reg [DATA_WIDTH-1:0] serialized_packet);
        reg [DATA_WIDTH-1:0] little_endian_pkt;
        integer i;
        begin
//            serialized_packet = {
//                pkt_dst_mac, pkt_src_mac, pkt_ethertype, pkt_ipv4_rest_1,protocol,pkt_ipv4_rest_2, pkt_src_ip,
//                pkt_dst_ip, pkt_src_port, pkt_dst_port, pkt_udp_length, pkt_udp_checksum,
//                ACK, flow_status, set_aoi_threshold, set_pkt_rate, pkt_seq_num, gen_timestamp,
//                AoI_Threshold, pkt_rate, pkt_payload
//            };
               little_endian_pkt = {
            pkt_dst_mac[47:40], pkt_dst_mac[39:32], pkt_dst_mac[31:24], pkt_dst_mac[23:16], pkt_dst_mac[15:8], pkt_dst_mac[7:0],
            pkt_src_mac[47:40], pkt_src_mac[39:32], pkt_src_mac[31:24], pkt_src_mac[23:16], pkt_src_mac[15:8], pkt_src_mac[7:0],
            pkt_ethertype[15:8], pkt_ethertype[7:0],
            pkt_ipv4_rest_1, protocol,
            pkt_ipv4_rest_2[15:8], pkt_ipv4_rest_2[7:0],
            pkt_src_ip[31:24], pkt_src_ip[23:16], pkt_src_ip[15:8], pkt_src_ip[7:0],
            pkt_dst_ip[31:24], pkt_dst_ip[23:16], pkt_dst_ip[15:8], pkt_dst_ip[7:0],
            pkt_src_port[15:8], pkt_src_port[7:0],
            pkt_dst_port[15:8], pkt_dst_port[7:0],
            pkt_udp_length[15:8], pkt_udp_length[7:0],
            pkt_udp_checksum[15:8], pkt_udp_checksum[7:0],
            reset_AoI,
            ACK,
            flow_status[1:0],
            set_aoi_threshold,
            set_pkt_rate,
            dummy_filler[1:0],
            pkt_seq_num[23:16], pkt_seq_num[15:8], pkt_seq_num[7:0],
            gen_timestamp[39:32], gen_timestamp[31:24], gen_timestamp[23:16], gen_timestamp[15:8], gen_timestamp[7:0],
            AoI_Threshold[39:32], AoI_Threshold[31:24], AoI_Threshold[23:16], AoI_Threshold[15:8], AoI_Threshold[7:0],
            pkt_rate[23:16], pkt_rate[15:8], pkt_rate[7:0],
            pkt_payload
        };
            
            // Convert to big-endian by reversing bytes
        for (i = 0; i < (DATA_WIDTH/8); i = i + 1) begin
            serialized_packet[(i*8) +: 8] = little_endian_pkt[DATA_WIDTH - ((i+1)*8) +: 8];
            end
        end
    endtask
    
    task serialize_frames( output reg [DATA_WIDTH-1:0] serialized_frames);
        begin   
            serialized_frames = {
                frame_payload
            };
        end
    endtask
    
    // Testbench stimulus
    initial begin
        // Initialize signals
        clk_i = 0;
        resetn_i = 0;
        s_axis_tvalid_i_0 = 0;
        s_axis_tdata_i_0 = 0;
        s_axis_tkeep_i_0 = 0;
        s_axis_tlast_i_0 = 0;
        s_axis_tuser_i_0 = 0;
        m_axis_tready_i_0 = 1;

        // Apply Reset
        #20;
        resetn_i = 1;
        #20;
        
        create_default_first_pkt_frame();
        create_default_pkt_frame();
        
        #1000;
        // Send Packet 1
        flow_status = 2'b01;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h01);
        
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h01);

        // Modify and Send Packet 2
        pkt_payload = 40'hC0A8002222;
        pkt_src_ip = 32'hC0A80003; // Change src_ip
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h02);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h02);
        
        pkt_payload = 40'hC0A8003333; // Change src_ip
        pkt_seq_num = 24'h00000002;
        gen_timestamp = 40'h000000002;
        flow_status = 2'b00;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h01);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h01);
        frame_payload = 511'hAAAAAAAAAAAAAAAAAAAAAAAAAAA;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h01);
        
        pkt_payload = 40'hD0A8004444; // Change src_ip
        pkt_seq_num = 24'h00000005;
        gen_timestamp = 40'h000000033;
        ACK = 1'h1;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h01);
        
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h01);
        frame_payload = 511'hAAAAAAAAAAAAAAAAAAAAAAAAAAA;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h01);
        
        pkt_payload = 40'hDDD8005555; // Change src_ip
        pkt_seq_num = 24'h00000001;
        gen_timestamp = 40'h0000000003;
        ACK = 1'h0;
        reset_AoI = 1'b1;
        flow_status = 2'b01;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h03);

        
        
        pkt_payload = 40'hD0A8006666; // Change src_ip
        pkt_seq_num = 24'h00000011;
        gen_timestamp = 40'h0000000003;
        ACK = 1'h0;
        reset_AoI = 1'b0;
        flow_status = 2'b00;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h02);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h02);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h02);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB111111111;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h02);
        
        
        pkt_payload = 40'hFFF8007777; // Change src_ip
        pkt_seq_num = 24'h00000011;
        gen_timestamp = 40'h0000000003;
        ACK = 1'h0;
        reset_AoI = 1'b0;
        flow_status = 2'b00;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB111111111;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h07);
        
        pkt_payload = 40'hDDDD008888; // Change src_ip
        pkt_seq_num = 24'h00000014;
        gen_timestamp = 40'h0000000003;
        ACK = 1'h0;
        reset_AoI = 1'b0;
        flow_status = 2'b01;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h04);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h04);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h04);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB111111111;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h04);
        
        #20;
        
        pkt_payload = 40'hAAAA009999; // Change src_ip
        pkt_seq_num = 24'h00000014;
        gen_timestamp = 40'h0000000003;
        ACK = 1'h0;
        reset_AoI = 1'b0;
        flow_status = 2'b11;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h04);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h04);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h04);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB111111111;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h04);
        
        
        pkt_payload = 40'hCCC800AAAA; // Change src_ip
        pkt_seq_num = 24'h00000011;
        gen_timestamp = 40'h0000000003;
        ACK = 1'h0;
        reset_AoI = 1'b0;
        flow_status = 2'b00;
        set_aoi_threshold = 1'b1;
        AoI_Threshold = 40'hAAAAAABBBB;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB111111111;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h07);
        
        
        pkt_payload = 40'h111800BBBB; // Change src_ip
        pkt_seq_num = 24'h00000011;
        gen_timestamp = 40'h0000000003;
        ACK = 1'h0;
        reset_AoI = 1'b0;
        flow_status = 2'b00;
        set_aoi_threshold = 1'b0;
        set_pkt_rate = 1'b1;
        AoI_Threshold = 40'hAAAAAABBBB;
        pkt_rate = 24'h00000222;
        serialize_first_pkt_frame(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b0, 8'h07);
        frame_payload = 511'hBBBBBBBBBBBBBBBBBBBBBBB111111111;
        serialize_frames(data);
        send_packet(data, 64'hFFFFFFFFFFFFFFFF, 1'b1, 8'h07);

        /*// Send four packets, each with two 64-bit frames
        send_packet(134217738, 8'hFF, 1'b0, 8'h01); // Packet 1, Frame 1
        send_packet(1, 8'hFF, 1'b1, 8'h01); // Packet 1, Frame 2

        send_packet(134217746, 8'hFF, 1'b0, 8'h02); // Packet 2, Frame 1
        send_packet(1, 8'hFF, 1'b1, 8'h02); // Packet 2, Frame 2

        send_packet(400'h0000000000000050, 8'hFF, 1'b0, 8'h01); // Packet 3, Frame 1
        send_packet(400'h0000000000000062, 8'hFF, 1'b0, 8'h01); // Packet 3, Frame 2
        send_packet(400'h0000000000000092, 8'hFF, 1'b1, 8'h01); // Packet 3, Frame 2
        
        send_packet(400'h0000000000000030, 8'hFF, 1'b0, 8'h03); // Packet 2, Frame 1
        send_packet(400'h0000000000000033, 8'hFF, 1'b1, 8'h03); // Packet 2, Frame 2
        
        send_packet(400'h0000000000000070, 8'hFF, 1'b0, 8'h02); // Packet 4, Frame 1
        send_packet(400'h0000000000000082, 8'hFF, 1'b0, 8'h02); // Packet 4, Frame 2
        send_packet(400'h0000000000000082, 8'hFF, 1'b0, 8'h02); // Packet 4, Frame 2
        send_packet(400'h0000000000000882, 8'hFF, 1'b1, 8'h02); // Packet 4, Frame 2
        
        send_packet(400'h0000000000000040, 8'hFF, 1'b0, 8'h04); // Packet 2, Frame 1
        send_packet(400'h0000000000000044, 8'hFF, 1'b1, 8'h04); // Packet 2, Frame 2
        
        send_packet(400'h00000000000000a1, 8'hFF, 1'b0, 8'h02); // Packet 2, Frame 1
        send_packet(400'h00000000000000aa, 8'hFF, 1'b1, 8'h02); // Packet 2, Frame 2
        
        send_packet(400'h00000000000000a1, 8'hFF, 1'b0, 8'h04); // Packet 2, Frame 1
        send_packet(400'h00000000000000a1, 8'hFF, 1'b0, 8'h04); // Packet 2, Frame 1
        send_packet(400'h00000000000000aa, 8'hFF, 1'b1, 8'h04); // Packet 2, Frame 2
        
        send_packet(400'h00000000000000a0, 8'hFF, 1'b0, 8'h05); // Packet 2, Frame 1
        send_packet(400'h00000000000000a1, 8'hFF, 1'b0, 8'h05); // Packet 2, Frame 1
        send_packet(400'h00000000000000aa, 8'hFF, 1'b1, 8'h05); // Packet 2, Frame 2
        
        send_packet(400'h0000000000000030, 8'hFF, 1'b0, 8'h06); // Packet 2, Frame 1
        send_packet(400'h0000000000000033, 8'hFF, 1'b1, 8'h06); // Packet 2, Frame 2
        
        send_packet(400'h0000000000000030, 8'hFF, 1'b0, 8'h07); // Packet 2, Frame 1
        send_packet(400'h0000000000000033, 8'hFF, 1'b1, 8'h07); // Packet 2, Frame 2
        
        #1500;
        //s_axis_tready_o_0 = 0;
        // Wait for data processing
        
        send_packet(400'h00000000000000b0, 8'hFF, 1'b0, 8'h05); // Packet 2, Frame 1
        send_packet(400'h00000000000000b1, 8'hFF, 1'b0, 8'h05); // Packet 2, Frame 1
        send_packet(400'h00000000000000ba, 8'hFF, 1'b1, 8'h05); // Packet 2, Frame 2
        
        send_packet(400'h00000000000000a1, 8'hFF, 1'b0, 8'h04); // Packet 2, Frame 1
        send_packet(400'h00000000000000a1, 8'hFF, 1'b0, 8'h04); // Packet 2, Frame 1
        send_packet(400'h00000000000000aa, 8'hFF, 1'b1, 8'h04); // Packet 2, Frame 2
        
        
        send_packet(400'h00000000000000a1, 8'hFF, 1'b0, 8'h02); // Packet 2, Frame 1
        send_packet(400'h00000000000000aa, 8'hFF, 1'b1, 8'h02); // Packet 2, Frame 2
        
        send_packet(400'h0000000000000001, 8'hFF, 1'b0, 8'h00); // Packet 2, Frame 1
        send_packet(400'h0000000000000000, 8'hFF, 1'b1, 8'h00); // Packet 2, Frame 2*/
        
        #9500;
        
        // End simulation
        $finish;
    end

    // Task to send a single frame of data
    task send_packet(input [DATA_WIDTH-1:0] tdata, input [KEEP_WIDTH-1:0] tkeep, input tlast, input [FLOW_ID_SIZE-1:0] tuser);
    begin
        // Wait until FIFO is ready to accept data
        while (~s_axis_tready_o_0) begin
            @(posedge clk_i);
        end

        // Send the frame at the next rising clock edge
        @(posedge clk_i);
        s_axis_tdata_i_0 = tdata;
        s_axis_tkeep_i_0 = tkeep;
        s_axis_tlast_i_0 = tlast;
        s_axis_tvalid_i_0 = 1'b1;
        s_axis_tuser_i_0 = tuser;

        // Wait for one clock cycle to deassert valid
        @(posedge clk_i);
        s_axis_tvalid_i_0 = 1'b0;
    end
    endtask

initial begin
    //$monitor("Time=%0t | Serialized Packet (Little-Endian): %h", $time, little_endian_pkt);
    $monitor("Time=%0t | Serialized Packet (Big-Endian): %h", $time, data);
end

endmodule
