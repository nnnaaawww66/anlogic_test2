#!/usr/bin/env python3
"""
UDP 图像接收器 - 保留所有像素（包括无效的）
"""

import subprocess
import time
import threading
import queue
import numpy as np
from PIL import Image, ImageTk
import tkinter as tk
from tkinter import filedialog, ttk, messagebox
import os

# ========== 配置 ==========
CONFIG = {
    "PORT": 2,
    "WIDTH": 640,
    "HEIGHT": 480,
}

TOTAL_PIXELS = CONFIG["WIDTH"] * CONFIG["HEIGHT"]

TSHARK_PATH = r"D:\Wireshark\tshark.exe"
NETWORK_INTERFACE = "9"

def extract_rgb_from_data(data):
    """提取 RGB，如果无效返回 None"""
    hex_vals = [f"{b:02x}" for b in data]
    non_zero = [val for val in reversed(hex_vals) if val != '00']
    if len(non_zero) >= 3:
        rgb_hex = list(reversed(non_zero[:3]))
        r, g, b = (int(x, 16) for x in rgb_hex)
        return (r, g, b)
    return None

def is_valid_pixel(rgb):
    """检查像素是否有效（至少2个非零值）"""
    if rgb is None:
        return False
    return sum(1 for x in rgb if x != 0) >= 2


class TsharkReceiver:
    def __init__(self, master):
        self.master = master
        master.title(f"UDP 图像接收器 (端口 {CONFIG['PORT']})")
        master.geometry("1000x800")
        
        self.image_data = np.zeros((TOTAL_PIXELS, 3), dtype=np.uint8)
        self.pixel_count = 0
        self.lock = threading.Lock()
        
        self.total_packets = 0
        self.valid_packets = 0
        self.invalid_packets = 0
        self.start_time = time.time()
        self.last_progress = 0
        
        self.running = True
        self.is_complete = False
        self.process = None
        
        self.data_queue = queue.Queue(maxsize=500000)
        
        self.setup_gui()
        
        threading.Thread(target=self.processor_loop, daemon=True).start()
        self.master.after(1000, self.start_capture)
        
        self.master.after(50, self.update_gui)
        self.master.after(1000, self.update_stats)
        self.master.protocol("WM_DELETE_WINDOW", self.on_close)
        
        print("=" * 70)
        print("  UDP 图像接收器 (保留所有像素)")
        print("=" * 70)
        print(f"  端口: {CONFIG['PORT']}")
        print(f"  网卡: {NETWORK_INTERFACE}")
        print(f"  总像素: {TOTAL_PIXELS}")
        print("  ⭐ 无效像素用黑色填充")
        print("=" * 70)
        print()
    
    def setup_gui(self):
        main_frame = tk.Frame(self.master)
        main_frame.pack(fill=tk.BOTH, expand=True, padx=10, pady=10)
        
        info_frame = tk.Frame(main_frame)
        info_frame.pack(fill=tk.X, pady=(0, 5))
        
        self.status_label = tk.Label(info_frame, text="🟡 启动中...", 
                                     font=("Arial", 12), fg="orange")
        self.status_label.pack(side=tk.LEFT)
        
        self.stats_label = tk.Label(info_frame, text="包: 0 | 有效: 0 | 无效: 0", 
                                    font=("Arial", 10))
        self.stats_label.pack(side=tk.RIGHT)
        
        progress_frame = tk.Frame(main_frame)
        progress_frame.pack(fill=tk.X, pady=(0, 5))
        
        self.progress_var = tk.StringVar(value="0.0%")
        tk.Label(progress_frame, textvariable=self.progress_var, width=6, 
                 font=("Arial", 10)).pack(side=tk.LEFT)
        
        self.progress = ttk.Progressbar(progress_frame, length=400, mode='determinate',
                                        maximum=TOTAL_PIXELS)
        self.progress.pack(side=tk.LEFT, fill=tk.X, expand=True)
        
        self.image_label = tk.Label(main_frame, bg="black")
        self.image_label.pack(fill=tk.BOTH, expand=True)
        self.photo = None
        self.show_black()
        
        btn_frame = tk.Frame(main_frame)
        btn_frame.pack(fill=tk.X, pady=(5, 0))
        
        self.save_btn = tk.Button(btn_frame, text="💾 保存图像", 
                                  command=self.save_image, state=tk.DISABLED,
                                  font=("Arial", 10), width=12)
        self.save_btn.pack(side=tk.LEFT, padx=5)
        
        self.clear_btn = tk.Button(btn_frame, text="🗑 清空", 
                                   command=self.clear_image,
                                   font=("Arial", 10), width=12)
        self.clear_btn.pack(side=tk.LEFT, padx=5)
        
        self.stop_btn = tk.Button(btn_frame, text="⏹ 停止", 
                                  command=self.stop_capture,
                                  font=("Arial", 10), width=12)
        self.stop_btn.pack(side=tk.RIGHT, padx=5)
    
    def show_black(self):
        black = np.zeros((CONFIG["HEIGHT"], CONFIG["WIDTH"], 3), dtype=np.uint8)
        img = Image.fromarray(black, 'RGB')
        self.photo = ImageTk.PhotoImage(img)
        self.image_label.config(image=self.photo)
    
    def start_capture(self):
        try:
            if not os.path.exists(TSHARK_PATH):
                self.status_label.config(text="❌ tshark 不存在", fg="red")
                return
            
            cmd = [
                TSHARK_PATH,
                '-i', NETWORK_INTERFACE,
                '-f', f'udp port {CONFIG["PORT"]}',
                '-T', 'fields',
                '-e', 'data.data',
                '-Y', 'udp',
                '-l'
            ]
            
            print(f"命令: {' '.join(cmd)}")
            print("🔄 开始抓包...")
            
            self.status_label.config(text="🟢 正在抓包...", fg="green")
            
            self.process = subprocess.Popen(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                bufsize=1
            )
            
            threading.Thread(target=self.read_output, daemon=True).start()
            
        except Exception as e:
            print(f"❌ 启动失败: {e}")
            self.status_label.config(text=f"❌ 错误: {str(e)[:30]}", fg="red")
    
    def read_output(self):
        try:
            line_count = 0
            while self.running and self.process:
                line_bytes = self.process.stdout.readline()
                if not line_bytes:
                    break
                
                line = None
                for encoding in ['utf-8', 'gbk', 'gb2312', 'cp936']:
                    try:
                        line = line_bytes.decode(encoding).strip()
                        break
                    except:
                        continue
                
                if not line:
                    continue
                
                hex_str = line.replace(':', '')
                if hex_str:
                    try:
                        data = bytes.fromhex(hex_str)
                        self.total_packets += 1
                        rgb = extract_rgb_from_data(data)
                        
                        # ⭐ 关键修改：无效像素也保留，用黑色填充
                        if rgb is not None and sum(1 for x in rgb if x != 0) >= 2:
                            self.valid_packets += 1
                            self.data_queue.put_nowait(rgb)
                        else:
                            self.invalid_packets += 1
                            # 无效像素用黑色填充
                            self.data_queue.put_nowait((0, 0, 0))
                        
                        line_count += 1
                        if line_count % 1000 == 0:
                            progress = self.total_packets / TOTAL_PIXELS * 100
                            print(f"  已抓取 {line_count} 个包, 有效 {self.valid_packets}, 无效(黑色) {self.invalid_packets}, 进度 {progress:.1f}%")
                    except:
                        pass
            
            print(f"✅ 抓包完成，共 {line_count} 个包")
            
        except Exception as e:
            print(f"❌ 读取错误: {e}")
        finally:
            if self.process:
                self.process = None
    
    def processor_loop(self):
        batch = []
        batch_size = 5000
        
        while self.running or not self.data_queue.empty():
            try:
                rgb = self.data_queue.get(timeout=0.05)
                batch.append(rgb)
                
                if len(batch) >= batch_size:
                    self.write_batch(batch)
                    batch = []
                    
            except queue.Empty:
                if batch:
                    self.write_batch(batch)
                    batch = []
                continue
                
        if batch:
            self.write_batch(batch)
    
    def write_batch(self, batch):
        if not batch:
            return
        
        with self.lock:
            available = TOTAL_PIXELS - self.pixel_count
            if available <= 0:
                return
            
            write_count = min(len(batch), available)
            if write_count > 0:
                self.image_data[self.pixel_count:self.pixel_count + write_count] = batch[:write_count]
                self.pixel_count += write_count
    
    def update_gui(self):
        if not self.running:
            return
        
        with self.lock:
            count = self.pixel_count
        
        progress = (count / TOTAL_PIXELS) * 100
        self.progress['value'] = min(count, TOTAL_PIXELS)
        self.progress_var.set(f"{min(progress, 100):.1f}%")
        
        if count >= TOTAL_PIXELS:
            if not self.is_complete:
                self.is_complete = True
                self.save_btn.config(state=tk.NORMAL)
                self.status_label.config(text="✅ 图像接收完成！", fg="blue")
                self.update_image()
                print(f"\n✅ 图像完成！总像素: {count}")
                print(f"   有效像素: {self.valid_packets}")
                print(f"   无效像素(黑色): {self.invalid_packets}")
        elif count > 0 and count % 2000 == 0:
            self.update_image()
        
        self.master.after(50, self.update_gui)
    
    def update_image(self):
        with self.lock:
            data = self.image_data.copy()
            count = self.pixel_count
        
        if count < TOTAL_PIXELS:
            data[count:] = 0
        
        try:
            img = Image.fromarray(data.reshape((CONFIG["HEIGHT"], CONFIG["WIDTH"], 3)), 'RGB')
            img = img.rotate(180)
            img.thumbnail((640, 480), Image.Resampling.LANCZOS)
            self.photo = ImageTk.PhotoImage(img)
            self.image_label.config(image=self.photo)
        except Exception as e:
            print(f"图像更新错误: {e}")
    
    def update_stats(self):
        if self.running:
            elapsed = time.time() - self.start_time
            rate = self.total_packets / elapsed if elapsed > 0 else 0
            
            self.stats_label.config(
                text=f"包: {self.total_packets} | 有效: {self.valid_packets} | "
                     f"无效(黑色): {self.invalid_packets} | 速率: {rate:.0f} pps"
            )
            self.master.after(1000, self.update_stats)
    
    def save_image(self):
        if self.pixel_count == 0:
            messagebox.showinfo("提示", "没有接收到任何像素")
            return
        
        with self.lock:
            data = self.image_data.copy()
            count = self.pixel_count
        
        if count < TOTAL_PIXELS:
            data[count:] = 0
        
        img = Image.fromarray(data.reshape((CONFIG["HEIGHT"], CONFIG["WIDTH"], 3)), 'RGB')
        img = img.rotate(180)
        
        file_path = filedialog.asksaveasfilename(
            defaultextension=".png",
            filetypes=[("PNG图片", "*.png"), ("JPEG图片", "*.jpg")]
        )
        if file_path:
            img.save(file_path)
            messagebox.showinfo("成功", f"图像已保存到:\n{file_path}")
    
    def clear_image(self):
        with self.lock:
            self.image_data.fill(0)
            self.pixel_count = 0
            self.is_complete = False
        self.save_btn.config(state=tk.DISABLED)
        self.progress['value'] = 0
        self.progress_var.set("0.0%")
        self.show_black()
        self.status_label.config(text="🟢 已清空", fg="green")
    
    def stop_capture(self):
        self.running = False
        if self.process:
            try:
                self.process.terminate()
            except:
                pass
            self.process = None
        self.stop_btn.config(state=tk.DISABLED, text="已停止")
        self.status_label.config(text="⏹ 已停止", fg="orange")
    
    def on_close(self):
        self.stop_capture()
        time.sleep(0.5)
        self.master.destroy()


if __name__ == "__main__":
    root = tk.Tk()
    app = TsharkReceiver(root)
    root.mainloop()