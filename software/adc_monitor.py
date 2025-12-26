#!/usr/bin/env python3
"""
ADC Data Acquisition Monitor
Real-time voltage waveform display and data logging

Author: hachi11111
Date: 2024-12
"""

import sys
import re
import csv
from datetime import datetime
from collections import deque

import serial
import serial.tools.list_ports
from PyQt5.QtWidgets import (
    QApplication, QMainWindow, QWidget, QVBoxLayout, QHBoxLayout,
    QPushButton, QComboBox, QLabel, QFileDialog, QGroupBox
)
from PyQt5.QtCore import QTimer
import pyqtgraph as pg


class ADCMonitor(QMainWindow):
    """Main window for ADC voltage monitoring application."""
    
    def __init__(self):
        super().__init__()
        self.setWindowTitle("ADC Voltage Monitor")
        self.setGeometry(100, 100, 900, 600)
        
        # Data storage
        self.max_points = 500
        self.voltage_data = deque(maxlen=self.max_points)
        self.time_data = deque(maxlen=self.max_points)
        self.record_data = []
        self.start_time = None
        self.is_recording = False
        
        # Serial port
        self.serial_port = None
        self.rx_buffer = ""
        
        self._init_ui()
        
        # Timer for serial data reading
        self.timer = QTimer()
        self.timer.timeout.connect(self._read_serial)
        
    def _init_ui(self):
        """Initialize the user interface."""
        central = QWidget()
        self.setCentralWidget(central)
        layout = QVBoxLayout(central)
        
        # Control panel
        ctrl_group = QGroupBox("Control")
        ctrl_layout = QHBoxLayout(ctrl_group)
        
        # Port selection
        ctrl_layout.addWidget(QLabel("Port:"))
        self.port_combo = QComboBox()
        self._refresh_ports()
        ctrl_layout.addWidget(self.port_combo)
        
        self.refresh_btn = QPushButton("Refresh")
        self.refresh_btn.clicked.connect(self._refresh_ports)
        ctrl_layout.addWidget(self.refresh_btn)
        
        # Baud rate
        ctrl_layout.addWidget(QLabel("Baud:"))
        self.baud_combo = QComboBox()
        self.baud_combo.addItems(["9600", "115200", "57600", "38400"])
        ctrl_layout.addWidget(self.baud_combo)
        
        # Connect button
        self.connect_btn = QPushButton("Connect")
        self.connect_btn.clicked.connect(self._toggle_connection)
        ctrl_layout.addWidget(self.connect_btn)
        
        ctrl_layout.addStretch()
        
        # Record button
        self.record_btn = QPushButton("Start Recording")
        self.record_btn.clicked.connect(self._toggle_record)
        self.record_btn.setEnabled(False)
        ctrl_layout.addWidget(self.record_btn)
        
        # Export button
        self.export_btn = QPushButton("Export CSV")
        self.export_btn.clicked.connect(self._export_csv)
        self.export_btn.setEnabled(False)
        ctrl_layout.addWidget(self.export_btn)
        
        # Clear button
        self.clear_btn = QPushButton("Clear")
        self.clear_btn.clicked.connect(self._clear_data)
        ctrl_layout.addWidget(self.clear_btn)
        
        layout.addWidget(ctrl_group)
        
        # Waveform plot
        self.plot_widget = pg.PlotWidget()
        self.plot_widget.setBackground('w')
        self.plot_widget.setLabel('left', 'Voltage', units='V')
        self.plot_widget.setLabel('bottom', 'Time', units='s')
        self.plot_widget.setTitle('Real-time Voltage Waveform')
        self.plot_widget.showGrid(x=True, y=True)
        self.plot_widget.setYRange(-2.5, 2.5)
        
        self.curve = self.plot_widget.plot(pen=pg.mkPen('b', width=2))
        layout.addWidget(self.plot_widget)
        
        # Status bar
        status_group = QGroupBox("Status")
        status_layout = QHBoxLayout(status_group)
        
        self.voltage_label = QLabel("Current Voltage: --")
        self.voltage_label.setStyleSheet("font-size: 18px; font-weight: bold;")
        status_layout.addWidget(self.voltage_label)
        
        status_layout.addStretch()
        
        self.status_label = QLabel("Status: Disconnected")
        status_layout.addWidget(self.status_label)
        
        self.count_label = QLabel("Recorded: 0")
        status_layout.addWidget(self.count_label)
        
        layout.addWidget(status_group)
        
    def _refresh_ports(self):
        """Refresh available serial ports."""
        self.port_combo.clear()
        ports = serial.tools.list_ports.comports()
        for port in ports:
            self.port_combo.addItem(
                f"{port.device} - {port.description}", 
                port.device
            )
            
    def _toggle_connection(self):
        """Toggle serial connection."""
        if self.serial_port is None:
            self._connect_serial()
        else:
            self._disconnect_serial()
            
    def _connect_serial(self):
        """Connect to serial port."""
        port = self.port_combo.currentData()
        baud = int(self.baud_combo.currentText())
        
        if not port:
            self.status_label.setText("Status: Please select a port")
            return
            
        try:
            self.serial_port = serial.Serial(port, baud, timeout=0.1)
            self.connect_btn.setText("Disconnect")
            self.status_label.setText(f"Status: Connected to {port}")
            self.record_btn.setEnabled(True)
            self.start_time = datetime.now()
            self.timer.start(50)
        except Exception as e:
            self.status_label.setText(f"Status: Connection failed - {e}")
            
    def _disconnect_serial(self):
        """Disconnect from serial port."""
        self.timer.stop()
        if self.serial_port:
            self.serial_port.close()
            self.serial_port = None
        self.connect_btn.setText("Connect")
        self.status_label.setText("Status: Disconnected")
        self.record_btn.setEnabled(False)
        
    def _read_serial(self):
        """Read data from serial port."""
        if not self.serial_port:
            return
            
        try:
            data = self.serial_port.read(256)
            if data:
                self.rx_buffer += data.decode('utf-8', errors='ignore')
                self._parse_data()
        except Exception as e:
            print(f"Read error: {e}")
            
    def _parse_data(self):
        """Parse received data."""
        while '\n' in self.rx_buffer:
            line, self.rx_buffer = self.rx_buffer.split('\n', 1)
            line = line.strip()
            
            # Match voltage value: "+2.499999" or "-1.234567"
            match = re.match(r'^([+-]?\d+\.\d+)$', line)
            if match:
                voltage = float(match.group(1))
                self._add_data_point(voltage)
                
    def _add_data_point(self, voltage):
        """Add a new data point."""
        elapsed = (datetime.now() - self.start_time).total_seconds()
        
        self.time_data.append(elapsed)
        self.voltage_data.append(voltage)
        
        self.curve.setData(list(self.time_data), list(self.voltage_data))
        self.voltage_label.setText(f"Current Voltage: {voltage:+.6f} V")
        
        if self.is_recording:
            self.record_data.append({
                'time': elapsed,
                'voltage': voltage,
                'timestamp': datetime.now().strftime('%Y-%m-%d %H:%M:%S.%f')
            })
            self.count_label.setText(f"Recorded: {len(self.record_data)}")
            
    def _toggle_record(self):
        """Toggle data recording."""
        if not self.is_recording:
            self.is_recording = True
            self.record_btn.setText("Stop Recording")
            self.export_btn.setEnabled(False)
        else:
            self.is_recording = False
            self.record_btn.setText("Start Recording")
            self.export_btn.setEnabled(len(self.record_data) > 0)
            
    def _export_csv(self):
        """Export recorded data to CSV."""
        if not self.record_data:
            return
            
        filename, _ = QFileDialog.getSaveFileName(
            self, "Export CSV",
            f"adc_data_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv",
            "CSV Files (*.csv)"
        )
        
        if filename:
            with open(filename, 'w', newline='', encoding='utf-8') as f:
                writer = csv.DictWriter(
                    f, 
                    fieldnames=['timestamp', 'time', 'voltage']
                )
                writer.writeheader()
                writer.writerows(self.record_data)
            self.status_label.setText(
                f"Status: Exported {len(self.record_data)} records"
            )
            
    def _clear_data(self):
        """Clear all data."""
        self.voltage_data.clear()
        self.time_data.clear()
        self.record_data.clear()
        self.curve.setData([], [])
        self.voltage_label.setText("Current Voltage: --")
        self.count_label.setText("Recorded: 0")
        self.export_btn.setEnabled(False)
        if self.start_time:
            self.start_time = datetime.now()
            
    def closeEvent(self, event):
        """Handle window close event."""
        self._disconnect_serial()
        event.accept()


if __name__ == '__main__':
    app = QApplication(sys.argv)
    window = ADCMonitor()
    window.show()
    sys.exit(app.exec_())
