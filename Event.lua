--!native
--!strict
--!optimize 2

--[=[
	A fast, fully typed scriptevent (signal) for Luau.

	https://github.com/rT0mmy/Event

	@class Event<T...>

	@method :Connect (callback: (T...) -> ()) -> Connection
	@method :Once (callback: (T...) -> ()) -> Connection
	@method :Wait (timeout: number?) -> T...
	@method :Fire (T...) -> ()
	@method :DisconnectAll () -> ()
	@method :Destroy () -> ()

	Implementation notes:
	- Connections live in a doubly linked list, so Connect and Disconnect are O(1)
	  and Fire allocates nothing.
	- Callbacks run on a reused coroutine, so a callback may yield without
	  blocking Fire or the other callbacks, while costing almost nothing when it doesn't.
	- Callbacks fire in the order they were connected. Connecting during a Fire
	  does not run the new callback in that Fire; disconnecting during a Fire
	  prevents a not-yet-run callback from running.
]=]

type Callback<T...> = (T...) -> ()

export type Connection<T...> = {
	Connected: boolean,

	Disconnect: (self: Connection<T...>) -> (),
}

export type Event<T...> = {
	Connect: (self: Event<T...>, callback: Callback<T...>) -> Connection<T...>,
	Once: (self: Event<T...>, callback: Callback<T...>) -> Connection<T...>,
	Wait: (self: Event<T...>, timeout: number?) -> T...,
	Fire: (self: Event<T...>, T...) -> (),

	DisconnectAll: (self: Event<T...>) -> (),
	Destroy: (self: Event<T...>) -> (),
}

type ConnectionImpl = {
	Connected: boolean,

	_event: EventImpl,
	_callback: (...any) -> (),
	_once: boolean,
	_thread: thread?, -- set for :Wait() connections; resumed directly instead of calling _callback
	_timer: thread?, -- :Wait() timeout, cancelled when the event fires first
	_id: number,
	_prev: ConnectionImpl?,
	_next: ConnectionImpl?,
}

type EventImpl = {
	_head: ConnectionImpl?,
	_tail: ConnectionImpl?,
	_nextId: number,
}

-- Reusable runner thread: callbacks are resumed on it instead of a fresh coroutine.
-- If a callback yields (or errors), the thread stays with it and a new one is made.
local freeThread: thread? = nil

local function acquireRunnerAndCall(callback: (...any) -> (), ...: any)
	local acquired = freeThread
	freeThread = nil
	callback(...)
	freeThread = acquired
end

local function runner(...: any)
	acquireRunnerAndCall(...)
	while true do
		acquireRunnerAndCall(coroutine.yield())
	end
end

local function noop() end

local ConnectionClass = {}
ConnectionClass.__index = ConnectionClass

local EventClass = {}
EventClass.__index = EventClass

local function disconnect(connection: ConnectionImpl)
	if not connection.Connected then
		return
	end
	connection.Connected = false

	local event = connection._event
	local prev, nextNode = connection._prev, connection._next

	if prev then
		prev._next = nextNode
	else
		event._head = nextNode
	end

	if nextNode then
		nextNode._prev = prev
	else
		event._tail = prev
	end

	-- connection._next is left intact on purpose: a Fire currently standing on
	-- this node must still be able to step forward to the rest of the list.
end

local function connect(self: EventImpl, callback: (...any) -> (), once: boolean): ConnectionImpl
	local id = self._nextId
	self._nextId = id + 1

	local tail = self._tail
	local connection: ConnectionImpl = setmetatable({
		Connected = true,

		_event = self,
		_callback = callback,
		_once = once,
		_thread = nil,
		_timer = nil,
		_id = id,
		_prev = tail,
		_next = nil,
	}, ConnectionClass) :: any

	if tail then
		tail._next = connection
	else
		self._head = connection
	end
	self._tail = connection

	return connection
end

--[=[
	Disconnects the Connection from its Event. Safe to call more than once.
]=]
function ConnectionClass.Disconnect(self: ConnectionImpl)
	disconnect(self)
end

--[=[
	Creates a new Connection for the Event.

	@param callback (T...) -> ()
	@return Connection<T...>
]=]
function EventClass.Connect(self: EventImpl, callback: (...any) -> ()): ConnectionImpl
	return connect(self, callback, false)
end

--[=[
	Creates a new single-use Connection; it disconnects itself right before its callback runs.

	@param callback (T...) -> ()
	@return Connection<T...>
]=]
function EventClass.Once(self: EventImpl, callback: (...any) -> ()): ConnectionImpl
	return connect(self, callback, true)
end

--[=[
	Yields the current thread until the Event fires and returns the fired values.
	If `timeout` (seconds) elapses first, the wait is cancelled and nothing is returned.

	@param timeout number?
	@return T...
]=]
function EventClass.Wait(self: EventImpl, timeout: number?): ...any
	local thread = coroutine.running()
	local connection = connect(self, noop, true)
	connection._thread = thread

	if timeout then
		connection._timer = task.delay(timeout, function()
			disconnect(connection)
			task.spawn(thread)
		end)
	end

	return coroutine.yield()
end

--[=[
	Fires the Event, running every Connection's callback with the given arguments.

	@param ... T...
]=]
function EventClass.Fire(self: EventImpl, ...: any)
	-- Connections created during this Fire get ids >= limit and are not run.
	local limit = self._nextId
	local node = self._head

	while node do
		if node._id >= limit then
			break
		end

		if node.Connected then
			local waiting = node._thread

			if waiting then
				disconnect(node)

				local timer = node._timer
				if timer then
					task.cancel(timer)
				end

				task.spawn(waiting, ...)
			else
				if node._once then
					disconnect(node)
				end

				if not freeThread then
					freeThread = coroutine.create(runner)
				end
				task.spawn(freeThread :: thread, node._callback, ...)
			end
		end

		node = node._next
	end
end

--[=[
	Disconnects every Connection. The Event stays usable afterwards.
]=]
function EventClass.DisconnectAll(self: EventImpl)
	local node = self._head
	while node do
		node.Connected = false
		node = node._next
	end

	self._head = nil
	self._tail = nil
end

--[=[
	Destroys the Event, disconnecting every Connection.
]=]
function EventClass.Destroy(self: EventImpl)
	EventClass.DisconnectAll(self)
end

--[=[
	Creates a new Event<T...>.

	@return Event<T...>
]=]
local function new<T...>(): Event<T...>
	return setmetatable({
		_head = nil,
		_tail = nil,
		_nextId = 0,
	}, EventClass) :: any
end

return new
