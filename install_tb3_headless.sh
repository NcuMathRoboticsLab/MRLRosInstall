#!/bin/bash

main() {
    echo ""
    echo "[Note] OS version  >>> Ubuntu 24.04 (Noble Numbat)"
    echo "[Note] Target ROS  >>> ROS 2 Jazzy Jalisco (ros-base / No-GUI)"
    echo "[Note] Target Bot  >>> TurtleBot3 (Default: burger)"
    echo "[Note] Workspace   >>> $HOME/colcon_ws"
    echo ""
    echo "PRESS [ENTER] TO CONTINUE THE INSTALLATION"
    echo "IF YOU WANT TO CANCEL, PRESS [CTRL] + [C]"
    { read -r < /dev/tty; } 2>/dev/null || true

    echo "[1/8] Set the target ROS version and name of colcon workspace..."
    ros_version=${ros_version:="jazzy"}
    colcon_workspace=${colcon_workspace:="colcon_ws"}
    tb3_model=${tb3_model:="burger"}

    echo "[2/8] Set Locale..."
    sudo apt update && sudo apt install -y locales
    sudo locale-gen en_US en_US.UTF-8
    sudo update-locale LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
    export LANG=en_US.UTF-8

    echo "[3/8] Setup ROS 2 Sources..."
    sudo apt install -y build-essential curl git lsb-release software-properties-common && sudo add-apt-repository -y universe
    ROS_APT_SOURCE_VERSION=$(curl -s https://api.github.com/repos/ros-infrastructure/ros-apt-source/releases/latest | grep -F "tag_name" | awk -F'"' '{print $4}')
    curl -L -o /tmp/ros2-apt-source.deb "https://github.com/ros-infrastructure/ros-apt-source/releases/download/${ROS_APT_SOURCE_VERSION}/ros2-apt-source_${ROS_APT_SOURCE_VERSION}.$(. /etc/os-release && echo ${UBUNTU_CODENAME:-${VERSION_CODENAME}})_all.deb"
    sudo dpkg -i /tmp/ros2-apt-source.deb

    echo "[4/8] Install ROS 2 Headless packages..."
    sudo apt update && sudo apt install -y \
      ros-$ros_version-ros-base \
      ros-$ros_version-joy \
      ros-$ros_version-teleop-twist-joy \
      ros-$ros_version-teleop-twist-keyboard \
      ros-$ros_version-laser-proc \
      ros-$ros_version-urdf \
      ros-$ros_version-xacro \
      ros-$ros_version-compressed-image-transport \
      ros-$ros_version-dynamixel-sdk \
      python3-rosdep \
      python3-vcstool \
      python3-argcomplete \
      python3-colcon-common-extensions

    echo "[5/8] Make the colcon workspace & Clone TurtleBot3 repos..."
    source /opt/ros/$ros_version/setup.bash
    mkdir -p "$HOME/$colcon_workspace/src" && cd "$HOME/$colcon_workspace/src" || exit
    git clone -b jazzy https://github.com/ROBOTIS-GIT/DynamixelSDK.git
    git clone -b jazzy https://github.com/ROBOTIS-GIT/turtlebot3_msgs.git
    git clone -b jazzy https://github.com/ROBOTIS-GIT/turtlebot3.git

    echo "[6/8] Install ROS dependencies via rosdep..."
    if [ ! -f /etc/ros/rosdep/sources.list.d/20-default.list ]; then
        sudo rosdep init
    fi
    rosdep update
    cd "$HOME/$colcon_workspace" || exit
    rosdep install -y --from-paths src --ignore-src --rosdistro "$ros_version"

    echo "[7/8] Build colcon workspace..."
    colcon build --symlink-install --cmake-args -DCMAKE_BUILD_TYPE=Release

    echo "[8/8] Configure environment variables and aliases..."
    case "$(basename "${SHELL:-bash}")" in
        zsh) TARGET_SHELL="zsh";  TARGET_SHELL_RC="$HOME/.zshrc" ;;
        *)   TARGET_SHELL="bash"; TARGET_SHELL_RC="$HOME/.bashrc" ;;
    esac
    touch "$TARGET_SHELL_RC"

    sed -i '/# >>> MRL ROS 2 >>>/,/# <<< MRL ROS 2 <<</d' "$TARGET_SHELL_RC"

    cat >> "$TARGET_SHELL_RC" <<EOF
# >>> MRL ROS 2 >>>
source /opt/ros/$ros_version/setup.$TARGET_SHELL
[ -f ~/$colcon_workspace/install/setup.$TARGET_SHELL ] && source ~/$colcon_workspace/install/setup.$TARGET_SHELL

alias eb='vim $TARGET_SHELL_RC'
alias nb='nano $TARGET_SHELL_RC'
alias sb='source $TARGET_SHELL_RC'

alias cw='cd ~/$colcon_workspace'
alias cs='cd ~/$colcon_workspace/src'
unalias cb 2>/dev/null
cb() {
    cd ~/$colcon_workspace || return
    colcon build --symlink-install "\$@" && source ~/$colcon_workspace/install/setup.$TARGET_SHELL
}

export ROS_DOMAIN_ID=30  # 0~101
# export ROS_AUTOMATIC_DISCOVERY_RANGE=LOCALHOST  # SUBNET by default
export TURTLEBOT3_MODEL=$tb3_model  # burger, waffle, waffle_pi
# <<< MRL ROS 2 <<<
EOF

    echo ""
    echo "[Complete!] ROS 2 $ros_version (Headless) installed."
    echo "Please restart your SSH session (recommended), or run: source $TARGET_SHELL_RC"
}

main "$@"
