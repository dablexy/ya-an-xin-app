"""启动前打印本机局域网 IP，方便在手机 APP 里填服务器地址。"""

import socket


def lan_ips():
    ips = []
    # 1) 用 UDP "拨号" 试探默认出口网卡，拿到最可能的局域网 IP
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.settimeout(0.5)
        s.connect(("8.8.8.8", 80))
        ips.append(s.getsockname()[0])
        s.close()
    except Exception:
        pass
    # 2) 再取主机名解析到的所有 IPv4，去掉回环/自动私有地址
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ip = info[4][0]
            if ip.startswith("127.") or ip.startswith("169.254."):
                continue
            if ip not in ips:
                ips.append(ip)
    except Exception:
        pass
    return ips


def main():
    ips = lan_ips()
    print("=" * 46)
    print(" 药安心 · 局域网服务器")
    print("=" * 46)
    if not ips:
        print(" 没检测到局域网 IP，请确认电脑已连上 WiFi/网线")
    else:
        print(" 手机 APP 里要填的后端地址：")
        for ip in ips:
            print("     http://%s:8000" % ip)
        print("")
        print(" 手机浏览器自测（能打开 JSON 就说明通了）：")
        print("     http://%s:8000/api/health" % ips[0])
    print("=" * 46, flush=True)


if __name__ == "__main__":
    main()
