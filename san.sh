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

# 检测TCP/UDP缓冲区状态
detect_buffer_status() {
    print_title "TCP/UDP缓冲区状态检测"
    
    print_info "核心缓冲区设置:"
    echo "----------------------------------------"
    sysctl net.core.rmem_max net.core.wmem_max 2>/dev/null | while read line; do
        print_color "$CYAN" "  $line"
    done
    
    print_info "TCP缓冲区设置:"
    echo "----------------------------------------"
    sysctl net.ipv4.tcp_rmem net.ipv4.tcp_wmem 2>/dev/null | while read line; do
        print_color "$CYAN" "  $line"
    done
    
    print_info "UDP缓冲区设置:"
    echo "----------------------------------------"
    echo "udp_mem: $(cat /proc/sys/net/ipv4/udp_mem 2>/dev/null)"
    echo "udp_rmem_min: $(cat /proc/sys/net/ipv4/udp_rmem_min 2>/dev/null)"
    echo "udp_wmem_min: $(cat /proc/sys/net/ipv4/udp_wmem_min 2>/dev/null)"
    
    # 评估当前设置
    print_info "缓冲区状态评估:"
    current_rmem=$(sysctl -n net.core.rmem_max 2>/dev/null)
    if [ "$current_rmem" -lt 33554432 ]; then
        print_warning "当前缓冲区设置较低，建议优化"
    elif [ "$current_rmem" -lt 134217728 ]; then
        print_info "当前缓冲区设置适中"
    else
        print_success "当前缓冲区设置良好"
    fi
    echo
}

# 核心网络优化
optimize_core() {
    print_title "核心网络优化"
    detect_buffer_status
    
    # 缓冲区优化选项
    echo
    print_info "请选择缓冲区优化级别:"
    echo "  [1] 16MB   - 轻度优化 (内存<1GB)"
    echo "  [2] 32MB   - 标准优化 (内存~1GB)" 
    echo "  [3] 64MB   - 推荐优化 (内存~2GB)"
    echo "  [4] 128MB  - 性能优化 (内存~4GB)"
    echo "  [5] 256MB  - 极致优化 (内存>4GB)"
    echo "  [0] 返回上一级"
    
    while true; do
        read -p "请输入选择 (0-5): " buffer_choice
        case $buffer_choice in
            0) return ;;
            1) BUFFER=16777216; DESC="16MB"; break ;;
            2) BUFFER=33554432; DESC="32MB"; break ;;
            3) BUFFER=67108864; DESC="64MB"; break ;;
            4) BUFFER=134217728; DESC="128MB"; break ;;
            5) BUFFER=268435456; DESC="256MB"; break ;;
            *) print_error "无效输入，请重新选择!" ;;
        esac
    done
    
    # 应用核心优化
    apply_core_optimization $BUFFER $DESC
}

# UDP缓冲区优化
optimize_udp() {
    print_title "UDP缓冲区优化"
    detect_buffer_status
    
    print_info "当前UDP缓冲区设置:"
    echo "udp_mem: $(cat /proc/sys/net/ipv4/udp_mem)"
    echo "udp_rmem_min: $(cat /proc/sys/net/ipv4/udp_rmem_min)"
    echo "udp_wmem_min: $(cat /proc/sys/net/ipv4/udp_wmem_min)"
    
    # 获取当前核心缓冲区大小作为参考
    CORE_BUFFER=$(sysctl -n net.core.rmem_max 2>/dev/null)
    if [ -z "$CORE_BUFFER" ] || [ "$CORE_BUFFER" -lt 67108864 ]; then
        CORE_BUFFER=67108864  # 默认64MB
    fi
    
    # UDP优化选项
    echo
    print_info "请选择UDP优化级别:"
    echo "  [1] 标准优化 (udp_mem: 与核心缓冲区同步)"
    echo "  [2] 性能优化 (udp_mem: 2倍核心缓冲区)"
    echo "  [3] 极致优化 (udp_mem: 4倍核心缓冲区)"
    echo "  [4] 自定义设置"
    echo "  [0] 返回上一级"
    
    while true; do
        read -p "请输入选择 (0-4): " udp_choice
        case $udp_choice in
            0) return ;;
            1) 
                UDP_MEM="$((CORE_BUFFER/2)) $CORE_BUFFER $((CORE_BUFFER*2))"
                UDP_RMEM_MIN=33554432
                UDP_WMEM_MIN=33554432
                break ;;
            2)
                UDP_MEM="$CORE_BUFFER $((CORE_BUFFER*2)) $((CORE_BUFFER*4))"
                UDP_RMEM_MIN=67108864
                UDP_WMEM_MIN=67108864
                break ;;
            3)
                UDP_MEM="$((CORE_BUFFER*2)) $((CORE_BUFFER*4)) $((CORE_BUFFER*8))"
                UDP_RMEM_MIN=134217728
                UDP_WMEM_MIN=134217728
                break ;;
            4)
                read -p "请输入udp_mem (三个值，如: 786432 1048576 1572864): " custom_udp_mem
                read -p "请输入udp_rmem_min (如: 65536): " custom_rmem_min
                read -p "请输入udp_wmem_min (如: 65536): " custom_wmem_min
                UDP_MEM="$custom_udp_mem"
                UDP_RMEM_MIN="$custom_rmem_min"
                UDP_WMEM_MIN="$custom_wmem_min"
                break ;;
            *) print_error "无效输入，请重新选择!" ;;
        esac
    done
    
    # 应用UDP优化
    apply_udp_optimization "$UDP_MEM" "$UDP_RMEM_MIN" "$UDP_WMEM_MIN"
}

# TCP缓冲区优化
optimize_tcp() {
    print_title "TCP缓冲区优化"
    detect_buffer_status
    
    print_info "当前TCP缓冲区设置:"
    sysctl net.ipv4.tcp_rmem net.ipv4.tcp_wmem 2>/dev/null
    
    # 获取当前核心缓冲区大小作为参考
    CORE_BUFFER=$(sysctl -n net.core.rmem_max 2>/dev/null)
    if [ -z "$CORE_BUFFER" ] || [ "$CORE_BUFFER" -lt 67108864 ]; then
        CORE_BUFFER=67108864  # 默认64MB
    fi
    
    # TCP优化选项
    echo
    print_info "请选择TCP优化级别:"
    echo "  [1] 标准优化 (与核心缓冲区同步)"
    echo "  [2] 高性能优化 (适合大带宽)"
    echo "  [3] 低延迟优化 (适合游戏)"
    echo "  [4] 自定义设置"
    echo "  [0] 返回上一级"
    
    while true; do
        read -p "请输入选择 (0-4): " tcp_choice
        case $tcp_choice in
            0) return ;;
            1)
                TCP_RMEM="2097152 $((CORE_BUFFER/4)) $CORE_BUFFER"
                TCP_WMEM="2097152 $((CORE_BUFFER/8)) $((CORE_BUFFER/2))"
                break ;;
            2)
                TCP_RMEM="4194304 $((CORE_BUFFER/2)) $CORE_BUFFER"
                TCP_WMEM="4194304 $((CORE_BUFFER/4)) $((CORE_BUFFER/2))"
                break ;;
            3)
                TCP_RMEM="8388608 $((CORE_BUFFER/4))"
                TCP_WMEM="8388608 $((CORE_BUFFER/4))"
                break ;;
            4)
                read -p "请输入tcp_rmem (三个值，如: 4096 87380 67108864): " custom_tcp_rmem
                read -p "请输入tcp_wmem (三个值，如: 4096 16384 33554432): " custom_tcp_wmem
                TCP_RMEM="$custom_tcp_rmem"
                TCP_WMEM="$custom_tcp_wmem"
                break ;;
            *) print_error "无效输入，请重新选择!" ;;
        esac
    done
    
    # 应用TCP优化
    apply_tcp_optimization "$TCP_RMEM" "$TCP_WMEM"
}

# 配置优化
optimize_config() {
    print_title "配置优化"
    
    print_info "请选择配置优化选项:"
    echo "  [1] 开启IPv4转发"
    echo "  [2] 优化连接跟踪"
    echo "  [3] 禁用IPv6 (如需要)"
    echo "  [4] 应用所有配置优化"
    echo "  [0] 返回上一级"
    
    while true; do
        read -p "请输入选择 (0-4): " config_choice
        case $config_choice in
            0) return ;;
            [1-4]) break ;;
            *) print_error "无效输入，请重新选择!" ;;
        esac
    done
    
    apply_config_optimization $config_choice
}

# 内核调优
optimize_kernel() {
    print_title "内核调优"
    
    print_warning "此操作将运行自动化内核调优脚本"
    read -p "是否继续? (y/N): " confirm
    if [[ $confirm =~ ^[Yy]$ ]]; then
        print_info "正在运行自动化内核调优..."
        # 这里可以调用您的自动化脚本
        bash -c "$(curl -fsSL https://raw.githubusercontent.com/buyi06/-Linux-/main/universal_optimize.sh)"
        print_success "内核调优完成!"
    else
        print_info "已取消内核调优"
    fi
}

# 应用核心优化函数
apply_core_optimization() {
    local buffer=$1
    local desc=$2
    
    print_info "正在应用核心优化: $desc"
    
    # 备份原配置
    cp /etc/sysctl.conf /etc/sysctl.conf.bak.$(date +%Y%m%d_%H%M%S)
    
    # 移除旧的缓冲区配置
    sed -i '/# Network Optimization/,/^# End Network Optimization/d' /etc/sysctl.conf
    
    # 添加新的优化配置
    cat >> /etc/sysctl.conf << EOF

# Network Optimization - San科技
net.core.rmem_max = $buffer
net.core.wmem_max = $buffer
net.core.rmem_default = $((buffer/4))
net.core.wmem_default = $((buffer/4))
net.core.netdev_max_backlog = $((buffer/2048))
net.core.optmem_max = $((buffer/32))
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_fastopen = 3
net.ipv4.ip_forward = 1
# End Network Optimization
EOF

    # 应用配置
    sysctl -p > /dev/null 2>&1
    
    print_success "核心优化完成! 当前缓冲区设置:"
    sysctl net.core.rmem_max net.core.wmem_max 2>/dev/null
}

# 应用UDP优化函数
apply_udp_optimization() {
    local udp_mem=$1
    local rmem_min=$2
    local wmem_min=$3
    
    print_info "正在应用UDP优化..."
    
    # 添加到sysctl配置
    if ! grep -q "net.ipv4.udp_mem" /etc/sysctl.conf; then
        echo "net.ipv4.udp_mem = $udp_mem" >> /etc/sysctl.conf
    else
        sed -i "s/^net.ipv4.udp_mem.*/net.ipv4.udp_mem = $udp_mem/" /etc/sysctl.conf
    fi
    
    if ! grep -q "net.ipv4.udp_rmem_min" /etc/sysctl.conf; then
        echo "net.ipv4.udp_rmem_min = $rmem_min" >> /etc/sysctl.conf
    else
        sed -i "s/^net.ipv4.udp_rmem_min.*/net.ipv4.udp_rmem_min = $rmem_min/" /etc/sysctl.conf
    fi
    
    if ! grep -q "net.ipv4.udp_wmem_min" /etc/sysctl.conf; then
        echo "net.ipv4.udp_wmem_min = $wmem_min" >> /etc/sysctl.conf
    else
        sed -i "s/^net.ipv4.udp_wmem_min.*/net.ipv4.udp_wmem_min = $wmem_min/" /etc/sysctl.conf
    fi
    
    # 应用配置
    sysctl -p > /dev/null 2>&1
    
    print_success "UDP优化完成!"
    print_info "新的UDP缓冲区设置:"
    echo "udp_mem: $(cat /proc/sys/net/ipv4/udp_mem)"
    echo "udp_rmem_min: $(cat /proc/sys/net/ipv4/udp_rmem_min)"
    echo "udp_wmem_min: $(cat /proc/sys/net/ipv4/udp_wmem_min)"
}

# 应用TCP优化函数
apply_tcp_optimization() {
    local tcp_rmem=$1
    local tcp_wmem=$2
    
    print_info "正在应用TCP优化..."
    
    # 添加到sysctl配置
    if ! grep -q "net.ipv4.tcp_rmem" /etc/sysctl.conf; then
        echo "net.ipv4.tcp_rmem = $tcp_rmem" >> /etc/sysctl.conf
    else
        sed -i "s/^net.ipv4.tcp_rmem.*/net.ipv4.tcp_rmem = $tcp_rmem/" /etc/sysctl.conf
    fi
    
    if ! grep -q "net.ipv4.tcp_wmem" /etc/sysctl.conf; then
        echo "net.ipv4.tcp_wmem = $tcp_wmem" >> /etc/sysctl.conf
    else
        sed -i "s/^net.ipv4.tcp_wmem.*/net.ipv4.tcp_wmem = $tcp_wmem/" /etc/sysctl.conf
    fi
    
    # 应用配置
    sysctl -p > /dev/null 2>&1
    
    print_success "TCP优化完成!"
    print_info "新的TCP缓冲区设置:"
    sysctl net.ipv4.tcp_rmem net.ipv4.tcp_wmem 2>/dev/null
}

# 应用配置优化函数
apply_config_optimization() {
    local choice=$1
    
    case $choice in
        1)
            echo "net.ipv4.ip_forward = 1" >> /etc/sysctl.conf
            print_success "已开启IPv4转发" ;;
        2)
            cat >> /etc/sysctl.conf << EOF
net.netfilter.nf_conntrack_max = 524288
net.netfilter.nf_conntrack_tcp_timeout_established = 3600
EOF
            print_success "已优化连接跟踪" ;;
        3)
            cat >> /etc/sysctl.conf << EOF
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
EOF
            print_success "已禁用IPv6" ;;
        4)
            cat >> /etc/sysctl.conf << EOF
net.ipv4.ip_forward = 1
net.netfilter.nf_conntrack_max = 524288
net.netfilter.nf_conntrack_tcp_timeout_established = 3600
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
EOF
            print_success "已应用所有配置优化" ;;
    esac
    
    sysctl -p > /dev/null 2>&1
}

# 基础网络优化主菜单（原optimize_network函数）
optimize_network() {
    while true; do
        print_title "基础网络优化"
        detect_buffer_status
        
        print_info "请选择优化选项:"
        echo "  [1] 核心缓冲区优化"
        echo "  [2] UDP缓冲区优化" 
        echo "  [3] TCP缓冲区优化"
        echo "  [4] 配置优化"
        echo "  [5] 内核调优 (自动化脚本)"
        echo "  [0] 返回主菜单"
        
        read -p "请输入选择 (0-5): " network_choice
        
        case $network_choice in
            0) break ;;
            1) optimize_core ;;
            2) optimize_udp ;;
            3) optimize_tcp ;;
            4) optimize_config ;;
            5) optimize_kernel ;;
            *) print_error "无效输入，请重新选择!" ;;
        esac
        
        echo
        read -p "按回车键继续..."
    done
}
# MTU自动调优模块
optimize_mtu() {
    print_title "MTU自动调优"
    
    read -p "请输入要测试的目标IP地址: " TARGET_IP
    
    if [ -z "$TARGET_IP" ]; then
        print_error "IP地址不能为空!"
        return 1
    fi
    
    # 测试IP连通性
    print_info "测试目标IP连通性..."
    if ! ping -c 2 -W 1 "$TARGET_IP" &> /dev/null; then
        print_error "无法连接到目标IP: $TARGET_IP"
        return 1
    fi
    
    print_success "目标IP连通性正常，开始MTU测试..."
    echo
    
    # 测试不同的MTU值
    declare -A mtu_results
    MTU_VALUES=(1420 1400 1300 1280 1200)
    
    for mtu in "${MTU_VALUES[@]}"; do
        print_info "测试MTU值: $mtu"
        result=$(ping -c 10 -M do -s $mtu -W 1 "$TARGET_IP" 2>/dev/null | grep -oP '\d+(?=% packet loss)')
        if [ -z "$result" ]; then
            packet_loss=100
        else
            packet_loss=$result
        fi
        mtu_results[$mtu]=$packet_loss
        print_color "$CYAN" "  - 丢包率: ${packet_loss}%"
    done
    
    # 分析结果并推荐最优MTU
    echo
    print_info "MTU测试结果分析:"
    BEST_MTU=""
    for mtu in "${MTU_VALUES[@]}"; do
        loss=${mtu_results[$mtu]}
        if [ "$loss" -eq 0 ]; then
            BEST_MTU=$mtu
            print_success "MTU $mtu: 0% 丢包 ✓ (推荐)"
        elif [ "$loss" -lt 10 ]; then
            print_warning "MTU $mtu: ${loss}% 丢包 ~ (可用)"
            if [ -z "$BEST_MTU" ]; then
                BEST_MTU=$mtu
            fi
        else
            print_error "MTU $mtu: ${loss}% 丢包 ✗ (不可用)"
        fi
    done
    
    if [ -n "$BEST_MTU" ]; then
        echo
        print_success "推荐使用 MTU: $BEST_MTU"
        print_info "WireGuard配置建议:"
        print_color "$YELLOW" "MTU = $((BEST_MTU - 60))"
        print_info "计算公式: 推荐MTU - 60 (安全余量)"
    else
        print_error "未找到合适的MTU值，请检查网络连接"
    fi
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

# 运行融合怪脚本
run_ecs_benchmark() {
    print_title "运行服务器性能测试 (融合怪脚本)"
    print_warning "此操作将运行全面的服务器性能测试，可能需要较长时间"
    read -p "是否继续? (y/N): " confirm
    if [[ $confirm =~ ^[Yy]$ ]]; then
        print_info "正在下载并运行融合怪测试脚本..."
        curl -L https://gitlab.com/spiritysdx/za/-/raw/main/ecs.sh -o ecs.sh && chmod +x ecs.sh && bash ecs.sh
        if [ $? -eq 0 ]; then
            print_success "服务器性能测试完成!"
        else
            print_error "测试脚本执行失败!"
        fi
    else
        print_info "已取消测试"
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
    print_color "$GREEN" "  [2] MTU自动调优"
    print_color "$GREEN" "  [3] 安装3X-UI (国际版)"
    print_color "$GREEN" "  [4] 安装3X-UI (国内版)"
    print_color "$GREEN" "  [5] 服务器性能测试 (融合怪脚本)"
    print_color "$RED"   "  [0] 退出"
    echo
}

# 主函数
main() {
    check_privileges "$@"
    
    while true; do
        show_menu
        read -p "请输入选择 (0-5): " choice
        
        case $choice in
            1)
                optimize_network
                ;;
            2)
                optimize_mtu
                ;;
            3)
                install_3xui_international
                ;;
            4)
                install_3xui_china
                ;;
            5)
                run_ecs_benchmark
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
