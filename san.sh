#!/bin/bash
# ====================================================
# Server Optimizer - 服务器优化脚本
# Author: San科技
# Contact: https://t.me/acsha1
# Description: 服务器网络优化与常用环境部署
# ====================================================

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# 彩色输出函数
print_color() { echo -e "${1}${2}${NC}"; }
print_info() { print_color "$BLUE" "[INFO] $1"; }
print_success() { print_color "$GREEN" "[SUCCESS] $1"; }
print_warning() { print_color "$YELLOW" "[WARNING] $1"; }
print_error() { print_color "$RED" "[ERROR] $1"; }
print_title() { print_color "$PURPLE" "=== $1 ==="; }

# 检查root权限，自动使用sudo
check_privileges() {
    if [ "$EUID" -ne 0 ]; then
        print_warning "未检测到root权限，尝试使用sudo..."
        if command -v sudo &> /dev/null; then
            exec sudo "$0" "$@"
        else
            print_error "请使用root权限运行此脚本!"
            exit 1
        fi
    fi
}

# 基础网络优化模块
optimize_network() {
    print_title "开始基础网络优化"
    
    # 检测系统信息
    print_info "检测系统信息..."
    OS=$(grep PRETTY_NAME /etc/os-release | cut -d= -f2 | tr -d '"')
    MEM_TOTAL=$(grep MemTotal /proc/meminfo | awk '{printf "%.0f", $2/1024/1024}')
    print_info "操作系统: $OS"
    print_info "内存总量: ${MEM_TOTAL}GB"
    
    # 检测BBR状态
    print_info "检测TCP拥塞控制算法..."
    CURRENT_CC=$(sysctl net.ipv4.tcp_congestion_control 2>/dev/null | awk '{print $3}')
    if [ "$CURRENT_CC" = "bbr" ]; then
        print_success "BBR 已经启用 (当前使用: $CURRENT_CC)"
    else
        print_warning "BBR 未启用 (当前使用: ${CURRENT_CC:-未设置})"
        read -p "是否启用BBR? (y/N): " enable_bbr_choice
        if [[ $enable_bbr_choice =~ ^[Yy]$ ]]; then
            print_info "正在启用BBR..."
            if ! grep -q "net.core.default_qdisc = fq" /etc/sysctl.conf; then
                echo "# BBR Configuration" >> /etc/sysctl.conf
                echo "net.core.default_qdisc = fq" >> /etc/sysctl.conf
                echo "net.ipv4.tcp_congestion_control = bbr" >> /etc/sysctl.conf
            fi
            sysctl -p > /dev/null 2>&1
            print_success "BBR 启用成功!"
        fi
    fi
    
    # 显示当前缓冲区设置
    print_info "当前网络缓冲区设置:"
    sysctl -a 2>/dev/null | grep -E '(rmem_max|wmem_max)' | head -2
    
    # 缓冲区优化选项
    echo
    print_info "请选择缓冲区优化级别:"
    echo "  [1] 16MB   - 轻度优化 (内存<1GB)"
    echo "  [2] 32MB   - 标准优化 (内存~1GB)" 
    echo "  [3] 64MB   - 推荐优化 (内存~2GB)"
    echo "  [4] 128MB  - 性能优化 (内存~4GB)"
    echo "  [5] 256MB  - 极致优化 (内存>4GB)"
    
    while true; do
        read -p "请输入选择 (1-5): " buffer_choice
        case $buffer_choice in
            1) BUFFER=16777216; DESC="16MB"; break ;;
            2) BUFFER=33554432; DESC="32MB"; break ;;
            3) BUFFER=67108864; DESC="64MB"; break ;;
            4) BUFFER=134217728; DESC="128MB"; break ;;
            5) BUFFER=268435456; DESC="256MB"; break ;;
            *) print_error "无效输入，请重新选择!" ;;
        esac
    done
    
    # 应用缓冲区优化
    print_info "正在应用缓冲区优化: $DESC"
    
    # 备份原配置
    cp /etc/sysctl.conf /etc/sysctl.conf.bak.$(date +%Y%m%d_%H%M%S)
    
    # 移除旧的缓冲区配置
    sed -i '/# Network Optimization/,/^# End Network Optimization/d' /etc/sysctl.conf
    
    # 添加新的优化配置
    cat >> /etc/sysctl.conf << EOF

# Network Optimization - San科技
net.core.rmem_max = $BUFFER
net.core.wmem_max = $BUFFER
net.core.rmem_default = $((BUFFER/4))
net.core.wmem_default = $((BUFFER/4))
net.core.netdev_max_backlog = $((BUFFER/2048))
net.core.optmem_max = $((BUFFER/32))
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_fastopen = 3
net.ipv4.ip_forward = 1
# End Network Optimization
EOF

    # 应用配置
    sysctl -p > /dev/null 2>&1
    
    print_success "网络优化完成! 当前缓冲区设置:"
    sysctl -a 2>/dev/null | grep -E '(rmem_max|wmem_max)' | head -2
    echo
    print_warning "建议重启服务器以确保所有优化生效: reboot"
}

# 安装3X-UI (国际版)
install_3xui_international() {
    print_title "开始安装 3X-UI (国际版)"
    print_warning "此操作将安装3X-UI面板，请确保服务器有足够资源"
    read -p "是否继续? (y/N): " confirm
    if [[ $confirm =~ ^[Yy]$ ]]; then
        print_info "正在下载并安装3X-UI..."
        bash <(curl -Ls https://raw.githubusercontent.com/xeefei/3x-ui/master/install.sh)
        if [ $? -eq 0 ]; then
            print_success "3X-UI 安装完成!"
        else
            print_error "3X-UI 安装失败!"
        fi
    else
        print_info "已取消安装"
    fi
}

# 安装3X-UI (国内版)
install_3xui_china() {
    print_title "开始安装 3X-UI (国内版)"
    print_warning "此操作将安装3X-UI面板，请确保服务器有足够资源"
    read -p "是否继续? (y/N): " confirm
    if [[ $confirm =~ ^[Yy]$ ]]; then
        print_info "正在下载并安装3X-UI国内版..."
        bash <(curl -Ls http://3x-ui.xkig.cn/install.sh)
        if [ $? -eq 0 ]; then
            print_success "3X-UI国内版 安装完成!"
        else
            print_error "3X-UI国内版 安装失败!"
        fi
    else
        print_info "已取消安装"
    fi
}

# 显示菜单
show_menu() {
    clear
    print_title "Server Optimizer - 服务器优化脚本"
    print_color "$CYAN" "作者: San科技"
    print_color "$CYAN" "联系: https://t.me/acsha1"
    echo
    print_color "$YELLOW" "请选择要优化的模块："
    echo
    print_color "$GREEN" "  [1] 基础网络优化 (BBR + 缓冲区)"
    print_color "$GREEN" "  [2] 安装3X-UI (国际版)"
    print_color "$GREEN" "  [3] 安装3X-UI (国内版)"
    print_color "$RED"   "  [0] 退出"
    echo
}

# 主函数
main() {
    check_privileges "$@"
    
    while true; do
        show_menu
        read -p "请输入选择 (0-3): " choice
        
        case $choice in
            1)
                optimize_network
                ;;
            2)
                install_3xui_international
                ;;
            3)
                install_3xui_china
                ;;
            0)
                print_info "感谢使用 San科技 优化脚本!"
                exit 0
                ;;
            *)
                print_error "无效选择，请重新输入!"
                ;;
        esac
        
        echo
        read -p "按回车键继续..."
    done
}

# 运行主函数
main "$@"
