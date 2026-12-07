def find_open_room(rooms: list):
    """First lobby with a free slot. Used when room:join has no room_id."""
    for room in rooms:
        if room.phase == "lobby" and len(room.members) < room.max_players:
            return room
    return None
