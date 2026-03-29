

touch passwd.new group.new shadow.new
> passwd.txt
> group.txt
> shadow.txt

while read -r line; do
    uid=$(echo "$line" | awk -F: '{print $3}')
    username=$(echo "$line" | awk -F: '{print $1}')
    gid=$(echo "$line" | awk -F: '{print $4}')

    if [ "$uid" -ge 1000 ]; then
        sed -i "/^$username:/d" passwd.new
        echo "$line" >> passwd.txt

        group_line=$(getent group "$gid")
        if [ -n "$group_line" ]; then
            group_name=$(echo "$group_line" | cut -d: -f1)
            sed -i "/^$group_name:/d" group.new
            echo "$group_line" >> group.txt
        fi
    fi
done < /etc/passwd

while read -r line; do
    username=$(echo "$line" | awk -F: '{print $1}')

    uid=$(grep "^$username:" /etc/passwd | awk -F: '{print $3}')
    
    if [ -n "$uid" ] && [ "$uid" -ge 1000 ]; then
        sed -i "/^$username:/d" shadow.new
        echo "$line" >> shadow.txt
    fi
done < /etc/shadow
