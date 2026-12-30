extends Node
## Red del modo versus: dos jugadores, uno crea la partida y el otro se une.
##
## Ahora usa ENet (IP y puerto: red local, o internet abriendo el puerto en el
## router). El resto del juego solo habla con Net.send() y la señal `message`,
## así que cambiar el transporte por salas de Steam (GodotSteam) no toca nada más.

signal rival_ready          ## conectado y saludados: ya se puede jugar
signal rival_left           ## el rival se ha ido (o se ha caído la conexión)
signal failed(reason: String)
signal message(msg: Dictionary)

const PORT := 24680
## Si cambia el formato de los mensajes, sube esto: dos versiones distintas no juegan.
const PROTOCOL := 1

var is_host := false
var rival_name := ""
var my_name := "JUGADOR"
var _peer: ENetMultiplayerPeer
var _rival_id := 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func(): pass)
	multiplayer.connection_failed.connect(func():
		close()
		failed.emit("NO SE PUDO CONECTAR"))
	multiplayer.server_disconnected.connect(func():
		close()
		rival_left.emit())


func online() -> bool:
	return _peer != null


func connected() -> bool:
	return _rival_id != 0 and rival_name != ""


## Crea la partida y espera a un rival.
func host(port := PORT) -> Error:
	close()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, 1)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	is_host = true
	return OK


## Se une a la partida de otro.
func join(address: String, port := PORT) -> Error:
	close()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(address.strip_edges(), port)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	is_host = false
	return OK


func close() -> void:
	if _peer:
		_peer.close()
	_peer = null
	_rival_id = 0
	rival_name = ""
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func send(msg: Dictionary) -> void:
	if _rival_id != 0:
		_recv.rpc_id(_rival_id, msg)


## Direcciones IPv4 de este equipo en la red local, para decírselas al rival.
func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


@rpc("any_peer", "reliable")
func _recv(msg: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != _rival_id:
		return
	if msg.get("t", "") == "hello":
		if int(msg.get("v", 0)) != PROTOCOL:
			failed.emit("EL RIVAL TIENE OTRA VERSION DEL JUEGO")
			close()
			return
		rival_name = str(msg.get("name", "RIVAL")).substr(0, 12)
		rival_ready.emit()
		return
	message.emit(msg)


func _on_peer_connected(id: int) -> void:
	if _rival_id != 0:
		return  # solo dos jugadores
	_rival_id = id
	_recv.rpc_id(id, {"t": "hello", "name": my_name, "v": PROTOCOL})


func _on_peer_disconnected(id: int) -> void:
	if id != _rival_id:
		return
	_rival_id = 0
	rival_name = ""
	rival_left.emit()
