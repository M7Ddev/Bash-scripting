#!/bin/bash

# Compute Node Setup Script with Bidirectional Passwordless SSH and Local Repo
# Usage: ./setup_node2.sh <headnode_password> <node_password>
# Example: ./setup_node2.sh root root

NODE_NAME="node4"
NODE_IP="192.168.56.109"
HEADNODE_NAME="server"
HEADNODE_IP="192.168.56.101"
HEADNODE_PASSWORD=${1:-root}
NODE_PASSWORD=${2:-root}
SHARED_DIR="/home/ddn"

echo "=== Setting up $NODE_NAME ($NODE_IP) to connect to $HEADNODE_NAME ($HEADNODE_IP) ==="

# 1. Set hostname
echo "[1/12] Setting hostname..."
hostnamectl set-hostname $NODE_NAME

# 2. Update /etc/hosts
echo "[2/12] Updating /etc/hosts..."
grep -q "$HEADNODE_IP" /etc/hosts || echo "$HEADNODE_IP $HEADNODE_NAME" >> /etc/hosts
grep -q "$NODE_IP" /etc/hosts || echo "$NODE_IP $NODE_NAME" >> /etc/hosts

# 3. Setup bidirectional SSH passwordless login
echo "[3/12] Setting up bidirectional SSH passwordless login..."
yum install -y expect nano

mkdir -p ~/.ssh && chmod 700 ~/.ssh
touch ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
touch ~/.ssh/known_hosts

# Generate SSH key on compute node if not exists
[ ! -f ~/.ssh/id_rsa.pub ] && ssh-keygen -t rsa -N '' -f ~/.ssh/id_rsa

# Copy compute node key to head node
expect << EOF
spawn ssh-copy-id -o StrictHostKeyChecking=no root@$HEADNODE_IP
expect {
    "password:" { send "$HEADNODE_PASSWORD\r"; exp_continue }
    eof
}
EOF

# Generate SSH key on head node if not exists
expect << EOF
spawn ssh root@$HEADNODE_IP "mkdir -p ~/.ssh && chmod 700 ~/.ssh && \
touch ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys && \
[ ! -f ~/.ssh/id_rsa.pub ] && ssh-keygen -t rsa -N '' -f ~/.ssh/id_rsa || true"
expect {
    "Are you sure you want to continue connecting" { send "yes\r"; exp_continue }
    "password:" { send "$HEADNODE_PASSWORD\r"; exp_continue }
    eof
}
EOF

# Copy head node key to compute node
expect << EOF
spawn scp -o StrictHostKeyChecking=no root@$HEADNODE_IP:~/.ssh/id_rsa.pub /tmp/headnode_key.pub
expect {
    "password:" { send "$HEADNODE_PASSWORD\r"; exp_continue }
    eof
}
EOF

if [ -f /tmp/headnode_key.pub ]; then
    cat /tmp/headnode_key.pub >> ~/.ssh/authorized_keys
    rm -f /tmp/headnode_key.pub
    echo "✓ Bidirectional SSH setup complete!"
else
    echo "✗ Failed to copy SSH key from head node."
fi

# 4. Disable SELinux & firewall
echo "[4/12] Disabling SELinux and Firewall..."
sed -i 's/^SELINUX=.*/SELINUX=disabled/' /etc/sysconfig/selinux
setenforce 0 2>/dev/null
systemctl stop firewalld
systemctl disable firewalld

# 5. Setup CD-ROM for local repo
echo "[5/12] Setting up CD-ROM for local repository..."
mkdir -p /cdrom
if [ -b /dev/cdrom ]; then
    mount /dev/cdrom /cdrom
elif [ -b /dev/sr0 ]; then
    mount /dev/sr0 /cdrom
else
    echo "WARNING: No CD-ROM device found. Please attach ISO manually."
fi
grep -q "/cdrom" /etc/fstab || echo "/dev/cdrom /cdrom iso9660 defaults 0 0" >> /etc/fstab

# 6. Configure repos (Base disabled, Media enabled)
echo "[6/12] Configuring YUM repos..."
cat > /etc/yum.repos.d/CentOS-Base.repo <<EOF
[base]
name=CentOS-\$releasever - Base
mirrorlist=http://mirrorlist.centos.org/?release=\$releasever&arch=\$basearch&repo=os&infra=\$infra
#baseurl=http://mirror.centos.org/centos/\$releasever/os/\$basearch/
gpgcheck=1
enabled=0
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-CentOS-7

[updates]
name=CentOS-\$releasever - Updates
mirrorlist=http://mirrorlist.centos.org/?release=\$releasever&arch=\$basearch&repo=updates&infra=\$infra
#baseurl=http://mirror.centos.org/centos/\$releasever/updates/\$basearch/
gpgcheck=1
enabled=0
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-CentOS-7
EOF

cat > /etc/yum.repos.d/CentOS-Media.repo <<EOF
[c7-media]
name=CentOS-\$releasever - Media
baseurl=file:///cdrom
gpgcheck=1
enabled=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-CentOS-7
EOF

# 7. Install NFS and mount shared directory
echo "[7/12] Installing NFS utilities and mounting shared directory..."
yum install -y libnfsidmap.x86_64 nfs-utils.x86_64 nfs4-acl-tools.x86_64
mkdir -p $SHARED_DIR
grep -q "$HEADNODE_IP:$SHARED_DIR" /etc/fstab || echo "$HEADNODE_IP:$SHARED_DIR $SHARED_DIR nfs defaults 0 0" >> /etc/fstab
mount -a

# 8. Install PBS MOM and environment modules
echo "[8/12] Installing PBS execution daemon and environment modules..."
yum install -y pbspro-execution-19.1.3-0.x86_64.rpm
yum install -y environment-modules

# 9. Configure PBS
echo "[9/12] Configuring PBS..."
cat > /etc/pbs.conf <<EOF
PBS_SERVER=$HEADNODE_NAME
PBS_START_SERVER=0
PBS_START_SCHED=0
PBS_START_COMM=0
PBS_START_MOM=1
EOF

mkdir -p /var/spool/pbs/mom_priv
echo "\$clienthost $HEADNODE_NAME" > /var/spool/pbs/mom_priv/config

# 10. Run PBS post-install and start service
echo "[10/12] Running PBS post-install and starting services..."
/opt/pbs/libexec/pbs_postinstall
/etc/init.d/pbs start
service pbs restart

# 11. Configure PBS server with qmgr commands
echo "[11/12] Configuring PBS server with qmgr commands..."
ssh root@$HEADNODE_IP "qmgr -c 'set server managers += root@*'"
ssh root@$HEADNODE_IP "qmgr -c 'set server operators += root@*'"
ssh root@$HEADNODE_IP "qmgr -c 'set queue hpcc acl_users += root@*'"
ssh root@$HEADNODE_IP "qmgr -c 'set server flatuid = true'"
ssh root@$HEADNODE_IP "qmgr -c 'set server acl_roots += root@*'"
ssh root@$HEADNODE_IP "qmgr -c 'create user root'"

# 12. Final verification
echo "[12/12] Checking PBS status..."
systemctl status pbs || echo "WARNING: PBS service may not be active."

echo "=== Compute node $NODE_NAME ($NODE_IP) setup complete with CD-ROM repo, bidirectional SSH, and PBS configured! ==="


