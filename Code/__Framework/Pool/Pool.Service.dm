
Service/PoolService
	var/list/pools = alist()

	proc
		getPool(poolType)
			if(!isPool(poolType))
				addPool(poolType, new poolType())
			return pools[poolType]
		
		addPool(poolType, pool)
			if(!isPool(pool))
				return FALSE
			// POOL-02 fix: release reference instead of del() — GC handles the old pool
			if(isPool(pools[poolType]))
				pools -= poolType
			pools[poolType] = pool
			return TRUE
		
		removePool(poolType)
			if(isPool(pools[poolType]))
				pools -= poolType  // POOL-02 fix: release reference, no del()
				return TRUE
			return FALSE
