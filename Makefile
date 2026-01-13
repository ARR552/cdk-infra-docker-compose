DOCKER_COMPOSE := docker compose -f docker-compose.yml

DOCKER_COMPOSE_L1_FEP_NETWORK := l1-fep-network
DOCKER_COMPOSE_AGGLAYER := agglayer
DOCKER_COMPOSE_OP_GETH_INIT := op-geth-init
DOCKER_COMPOSE_OP_GETH := op-geth
DOCKER_COMPOSE_OP_NODE := op-node
DOCKER_COMPOSE_OP_BATCHER := op-batcher
DOCKER_COMPOSE_OP_SUCCINCT_PROPOSER := op-succinct-proposer
DOCKER_COMPOSE_OP_SUCCINCT_PROPOSER_FETCH_L2OO_CONFIG := op-succinct-proposer-fetch-l2oo-config
DOCKER_COMPOSE_POSTGRESQL := postgresql
DOCKER_COMPOSE_AGGKIT_PROVER_VKEY_SELECTOR := aggkit-prover-vkey-selector
DOCKER_COMPOSE_AGGKIT_PROVER_VKEY := aggkit-prover-vkey
DOCKER_COMPOSE_AGGKIT_PROVER := aggkit-prover
DOCKER_COMPOSE_AGGKIT := aggkit
DOCKER_COMPOSE_BRIDGE_SERVICE := bridge-service

RUN_L1_FEP_NETWORK := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_L1_FEP_NETWORK)
RUN_AGGLAYER := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_AGGLAYER)
RUN_OP_GETH_INIT := $(DOCKER_COMPOSE) up $(DOCKER_COMPOSE_OP_GETH_INIT)
RUN_OP_GETH := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_OP_GETH)
RUN_OP_NODE := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_OP_NODE)
RUN_OP_BATCHER := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_OP_BATCHER)
RUN_OP_SUCCINCT_PROPOSER := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_OP_SUCCINCT_PROPOSER)
RUN_OP_SUCCINCT_PROPOSER_FETCH_L2OO_CONFIG := $(DOCKER_COMPOSE) up $(DOCKER_COMPOSE_OP_SUCCINCT_PROPOSER_FETCH_L2OO_CONFIG)
RUN_POSTGRESQL := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_POSTGRESQL)
RUN_AGGKIT_PROVER_VKEY_SELECTOR := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_AGGKIT_PROVER_VKEY_SELECTOR)
RUN_AGGKIT_PROVER_VKEY := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_AGGKIT_PROVER_VKEY)
RUN_AGGKIT_PROVER := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_AGGKIT_PROVER)
RUN_AGGKIT := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_AGGKIT)
RUN_BRIDGE_SERVICE := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_BRIDGE_SERVICE)

STOP := $(DOCKER_COMPOSE) down --remove-orphans
STOP_OP_SUCCINCT_PROPOSER := $(DOCKER_COMPOSE) down $(DOCKER_COMPOSE_OP_SUCCINCT_PROPOSER) && $(DOCKER_COMPOSE) rm -f $(DOCKER_COMPOSE_OP_SUCCINCT_PROPOSER)
STOP_POSTGRESQL := $(DOCKER_COMPOSE) down $(DOCKER_COMPOSE_POSTGRESQL) && $(DOCKER_COMPOSE) rm -f $(DOCKER_COMPOSE_POSTGRESQL)

SHELL := /bin/bash
.ONESHELL:
.SHELLFLAGS := -euo pipefail -c

.PHONY: run-fep
run-fep: ## runs all services
	$(RUN_L1_FEP_NETWORK)
	$(MAKE) op-deployer
# 	sed -i -e 's|^genesis-block = "0x[0-9a-fA-F]\{40\}"|genesis-block = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .deploymentRollupManagerBlockNumber)"'"|' ./config/agglayer-config.toml
	sed -i -e 's|^rollup-manager-contract = "0x[0-9a-fA-F]\{40\}"|rollup-manager-contract = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonRollupManagerAddress)"'"|' ./config/agglayer-config.toml
	sed -i -e 's|^polygon-zkevm-global-exit-root-v2-contract = "0x[0-9a-fA-F]\{40\}"|polygon-zkevm-global-exit-root-v2-contract = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonZkEVMGlobalExitRootAddress)"'"|' ./config/agglayer-config.toml
	$(RUN_AGGLAYER)
	$(RUN_OP_GETH_INIT)
	$(RUN_OP_GETH)
	$(RUN_OP_NODE)
	sleep 25
	$(RUN_POSTGRESQL)
	sleep 5
	export VERIFIER_ADDRESS=$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .aggLayerGatewayAddress)
	export L2OO_ADDRESS=$$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress)
	echo "VERIFIER_ADDRESS: $$VERIFIER_ADDRESS"
	echo "L2OO_ADDRESS: $$L2OO_ADDRESS"
	curl -s -X POST -H "Content-Type: application/json" -d '{"jsonrpc":"2.0","method":"optimism_rollupConfig","params":[],"id":1}' http://localhost:8547 | jq '.result' > /tmp/op-data/op-succinct-proposer/configs/L2/2151908.json
	$(RUN_OP_SUCCINCT_PROPOSER_FETCH_L2OO_CONFIG)
	export ROLLUP_CONFIG_HASH=$$(cat /tmp/op-data/op-succinct-proposer/opsuccinctl2ooconfig.json | jq -r .rollupConfigHash)
	echo "ROLLUP_CONFIG_HASH: $$ROLLUP_CONFIG_HASH"
#	Fix the rollup config hash in the l1-fep-network
	init_rollup_config_hash=$$(cast rpc --rpc-url http://localhost:8545 eth_getStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) "0xc6915fec25626e33a89ab02e326f2680fcbfd756b7692722484cab2a30840baf" latest)
	cast rpc --rpc-url http://localhost:8545 anvil_setStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress)  "0xc6915fec25626e33a89ab02e326f2680fcbfd756b7692722484cab2a30840baf" $$ROLLUP_CONFIG_HASH
	final_rollup_config_hash=$$(cast rpc --rpc-url http://localhost:8545 eth_getStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) "0xc6915fec25626e33a89ab02e326f2680fcbfd756b7692722484cab2a30840baf" latest)
	echo "Final rollup config hash: $$final_rollup_config_hash"
	if [ "$$init_rollup_config_hash" == "$$final_rollup_config_hash" ]; then
		echo "ERROR: Rollup config hash was not updated"; \
		exit 1; \
	fi
	echo "Rollup config hash successfully updated"
	STARTING_TIMESTAMP_SLOT=$$(printf "0x%064x" 118)
	NEW_STARTING_TIMESTAMP=$$(printf "0x%064x" $$(cat /tmp/op-data/op-succinct-proposer/opsuccinctl2ooconfig.json | jq -r .startingTimestamp))
	init_starting_timestamp=$$(cast rpc --rpc-url http://localhost:8545 eth_getStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) $$STARTING_TIMESTAMP_SLOT latest)
	cast rpc --rpc-url http://localhost:8545 anvil_setStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) $$STARTING_TIMESTAMP_SLOT $$NEW_STARTING_TIMESTAMP
	final_starting_timestamp=$$(cast rpc --rpc-url http://localhost:8545 eth_getStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) $$STARTING_TIMESTAMP_SLOT latest)
	echo "Final starting timestamp: $$final_starting_timestamp"
	if [ "$$init_starting_timestamp" == "$$final_starting_timestamp" ]; then
		echo "ERROR: Starting timestamp was not updated"; \
		exit 1; \
	fi
	STARTING_OUTPUTROOT_SLOT=$$(cast keccak $$(cast abi-encode "f(uint256)" 116))
	NEW_STARTING_OUTPUTROOT=$$(cat /tmp/op-data/op-succinct-proposer/opsuccinctl2ooconfig.json | jq -r .startingOutputRoot)
	init_starting_outputroot=$$(cast rpc --rpc-url http://localhost:8545 eth_getStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) $$STARTING_OUTPUTROOT_SLOT latest)
	cast rpc --rpc-url http://localhost:8545 anvil_setStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) $$STARTING_OUTPUTROOT_SLOT $$NEW_STARTING_OUTPUTROOT
	final_starting_outputroot=$$(cast rpc --rpc-url http://localhost:8545 eth_getStorageAt $$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress) $$STARTING_OUTPUTROOT_SLOT latest)
	echo "Final starting output root: $$final_starting_outputroot"
	if [ "$$init_starting_outputroot" == "$$final_starting_outputroot" ]; then
		echo "ERROR: Starting output root was not updated"; \
		exit 1; \
	fi
#	Run the proposer with the correct rollup config hash
	VERIFIER_ADDRESS=$$VERIFIER_ADDRESS L2OO_ADDRESS=$$L2OO_ADDRESS $(RUN_OP_SUCCINCT_PROPOSER)
	$(MAKE) deploy-l2-sovereign-smc
	export L2_GER_PROXY_ADDR=$$(cat /tmp/op-data/l2_deploy_output.json | jq -r .ger_proxy_addr)
	sed -i -e 's|^polygon-rollup-manager = "0x[0-9a-fA-F]\{40\}"|polygon-rollup-manager = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonRollupManagerAddress)"'"|' -e 's|^global-exit-root-manager-v2-sovereign-chain = "0x[0-9a-fA-F]\{40\}"|global-exit-root-manager-v2-sovereign-chain = "'"$$L2_GER_PROXY_ADDR"'"|' ./config/aggkit-prover.toml
	$(RUN_AGGKIT_PROVER)
	sed -i -e 's|^GlobalExitRootAddr = "0x[0-9a-fA-F]\{40\}"|GlobalExitRootAddr = "'"$$L2_GER_PROXY_ADDR"'"|' -e 's|^GlobalExitRootL2 = "0x[0-9a-fA-F]\{40\}"|GlobalExitRootL2 = "'"$$L2_GER_PROXY_ADDR"'"|' ./config/aggkit-config.toml
	sed -i -e 's|^SovereignRollupAddr = "0x[0-9a-fA-F]\{40\}"|SovereignRollupAddr = "'"$$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress)"'"|' -e 's|^polygonZkEVMAddress = "0x[0-9a-fA-F]\{40\}"|polygonZkEVMAddress = "'"$$(docker exec -ti l1-fep-network cat /config/create_rollup_output.json | jq -r .rollupAddress)"'"|' ./config/aggkit-config.toml
	sed -i -e 's|^L1ChainID = "[0-9]"|L1ChainID = "'"2151908"'"|' ./config/aggkit-config.toml
	sed -i -e 's|^polygonZkEVMGlobalExitRootAddress = "0x[0-9a-fA-F]\{40\}"|polygonZkEVMGlobalExitRootAddress = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonZkEVMGlobalExitRootAddress)"'"|' ./config/aggkit-config.toml
	sed -i -e 's|^polygonRollupManagerAddress = "0x[0-9a-fA-F]\{40\}"|polygonRollupManagerAddress = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonRollupManagerAddress)"'"|' -e 's|^RollupManagerAddr = "0x[0-9a-fA-F]\{40\}"|RollupManagerAddr = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonRollupManagerAddress)"'"|' ./config/aggkit-config.toml
	sed -i -e 's|^polTokenAddress = "0x[0-9a-fA-F]\{40\}"|polTokenAddress = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polTokenAddress)"'"|' ./config/aggkit-config.toml
	export L2_BRIDGE_PROXY_ADDR=$$(cat /tmp/op-data/l2_deploy_output.json | jq -r .bridge_proxy_addr)
	perl -0777 -i -pe '
	my $$new_bridge_l2 = $$ENV{L2_BRIDGE_PROXY_ADDR};

	# [L2Config] -> BridgeAddr
	s/(\[L2Config\][^\[]*?\bBridgeAddr\s*=\s*")[^"]*(")/$$1$$new_bridge_l2$$2/sg;

	# [BridgeL2Sync] -> BridgeAddr
	s/(\[BridgeL2Sync\][^\[]*?\bBridgeAddr\s*=\s*")[^"]*(")/$$1$$new_bridge_l2$$2/sg;

	# [ClaimSponsor] -> BridgeAddrL2
	s/(\[ClaimSponsor\][^\[]*?\bBridgeAddrL2\s*=\s*")[^"]*(")/$$1$$new_bridge_l2$$2/sg;
	' ./config/aggkit-config.toml

	export NEW_L1_BRIDGE_ADDR=$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonZkEVMBridgeAddress)
	perl -0777 -i -pe '
	my $$new = $$ENV{NEW_L1_BRIDGE_ADDR};

	s/(\[L1Config\][^\[]*?\bBridgeAddr\s*=\s*")[^"]*(")/$$1$$new$$2/sg;
	' ./config/aggkit-config.toml
	$(RUN_AGGKIT)
	$(RUN_OP_BATCHER)
	sed -i -e 's|^PolygonBridgeAddress = "0x[0-9a-fA-F]\{40\}"|PolygonBridgeAddress = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonZkEVMBridgeAddress)"'"|' ./config/bridge-service-config.toml
	sed -i -e 's|^PolygonZkEVMGlobalExitRootAddress = "0x[0-9a-fA-F]\{40\}"|PolygonZkEVMGlobalExitRootAddress = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonZkEVMGlobalExitRootAddress)"'"|' ./config/bridge-service-config.toml
	sed -i -e 's|^PolygonRollupManagerAddress = "0x[0-9a-fA-F]\{40\}"|PolygonRollupManagerAddress = "'"$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonRollupManagerAddress)"'"|' ./config/bridge-service-config.toml
	sed -i -E 's|^(L2PolygonBridgeAddresses[[:space:]]*=[[:space:]]*)\[[^]]*\]|\1["'"$$L2_BRIDGE_PROXY_ADDR"'"]|' ./config/bridge-service-config.toml
	sed -i -E 's|^(L2PolygonZkEVMGlobalExitRootAddresses[[:space:]]*=[[:space:]]*)\[[^]]*\]|\1["'"$$L2_GER_PROXY_ADDR"'"]|' ./config/bridge-service-config.toml
	$(RUN_BRIDGE_SERVICE)

.PHONY: run-fep-network
run-fep-network: ## Runs the l1 fep network
	$(RUN_L1_FEP_NETWORK)

.PHONY: run-agglayer-prover
run-agglayer-prover: ## Runs the agglayer prover
	$(RUN_AGGLAYER_PROVER)

.PHONY: stop
stop: ## Stops all services
	$(STOP)
	docker rm -f op-geth-init 2>/dev/null || true

.PHONY: fund-accounts 
fund-accounts:
	set -euo pipefail
	mkdir -p /tmp/fund-scripts
	cd /tmp/fund-scripts
	curl -O https://raw.githubusercontent.com/agglayer/optimism-package/refs/heads/overlay/main/static_files/scripts/fund.sh
	chmod +x fund.sh
	export DEPLOYER_PRIVATE_KEY="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
	export FUND_PRIVATE_KEY="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
	export FUND_VALUE="10ether"
	export L1_RPC_URL="http://localhost:8545"
	# Fix hardcoded paths in the script
	sed -i 's|/network-data|.|g' fund.sh
	sed -i 's|--priority-gas-price 1gwei|--gas-price 1gwei|g' fund.sh
	./fund.sh 2151908
	jq . ./wallets.json
# 	Fund aggkit account
	cast send --rpc-url "http://localhost:8545" --private-key $$FUND_PRIVATE_KEY --value $$FUND_VALUE 0x0b68058E5b2592b1f472AdFe106305295A332A7C

.PHONY: op-deployer
op-deployer:
	set -euo pipefail
	$(RUN_L1_FEP_NETWORK)
	sleep 3
	$(MAKE) fund-accounts
	# Clean up
	docker rm -f op-deployer >/dev/null 2>&1 || true
	# Create tmp working dir
	rm -rf /tmp/op-deployer-output
	mkdir -p /tmp/op-deployer-output
	cd /tmp/op-deployer-output
	# Run the container and keep it running with volume mount
	docker run -u root --name op-deployer europe-west2-docker.pkg.dev/prj-polygonlabs-devtools-dev/public/op-deployer:v0.5.1-cdk
	docker cp op-deployer:. /tmp/op-deployer-output
	docker rm -f op-deployer
	# Init op-deployer env
	cd /tmp/op-deployer-output
	cp /tmp/op-deployer-output/usr/local/bin/op-deployer /tmp/op-deployer-output
	./op-deployer init --intent-config-type custom --l1-chain-id 1337 --l2-chain-ids 2151908 --workdir ./
	# Create intent file
	cat > /tmp/op-deployer-output/intent.toml << 'EOF'
	configType = "custom"
	fundDevAccounts = true
	l1ChainID = 1337
	l1ContractsLocator = "embedded"
	l2ContractsLocator = "embedded"
	[superchainRoles]
	ProtocolVersionsOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	SuperchainGuardian = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	SuperchainProxyAdminOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	Challenger = "0xAF4186A3A3cE26558CbD335AD0c616D6F997072d"
	[[chains]]
	id = "0x000000000000000000000000000000000000000000000000000000000020d5e4"
	baseFeeVaultRecipient = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	eip1559Denominator = 50
	eip1559DenominatorCanyon = 250
	eip1559Elasticity = 6
	gasLimit = 60000000
	l1FeeVaultRecipient = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	operatorFeeConstant = 0
	operatorFeeScalar = 0
	sequencerFeeVaultRecipient = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	minBaseFee = 0
	daFootprintGasScalar = 0
	[chains.roles]
		batcher = "0xD3F2c5AFb2D76f5579F326b0cD7DA5F5a4126c35"
		challenger = "0xAF4186A3A3cE26558CbD335AD0c616D6F997072d"
		l1ProxyAdminOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
		l2ProxyAdminOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
		proposer = "0xDFfA3C478Be83a91286c04721d2e5DF9A133b93F"
		systemConfigOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
		unsafeBlockSigner = "0x8545C053457e96305221aF08d14B4eF641D0ab18"
	EOF

	cast send --rpc-url http://localhost:8545 --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 0x8943545177806ED17B9F23F0a21ee5948eCaa776 --value 50ether
	cast send --rpc-url http://localhost:8545 --private-key 0xbcdf20249abf0ed6d944c0288fad489e33f66b3960d9e6229c1cd214ed3bbe31 0x3fab184622dc19b6109349b94811493bf2a45362 --value 10ether
	# Bootstrap: deploy deterministic deployer
	tx_hash=$$(cast rpc --rpc-url http://localhost:8545 eth_sendRawTransaction 0xf8a58085174876e800830186a08080b853604580600e600039806000f350fe7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe03601600081602082378035828234f58015156039578182fd5b8082525050506014600cf31ba02222222222222222222222222222222222222222222222222222222222222222a02222222222222222222222222222222222222222222222222222222222222222 | jq -r '.')
	deterministic_deployer=$$(cast receipt $${tx_hash} --json | jq -r .contractAddress)
	echo "deterministic deployer: $${deterministic_deployer}"
	cat > predeployed_allocs.json <<'EOF'
	{
		"0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266": {
			"balance": "0x3635C9ADC5DEA00000"
		},
		"0xc653eCD4AC5153a3700Fb13442Bcf00A691cca16": {
			"balance": "0x3635C9ADC5DEA00000"
		},
		"0x0b68058E5b2592b1f472AdFe106305295A332A7C": {
			"balance": "0x3635C9ADC5DEA00000"
		}
	}
	EOF
	./op-deployer apply --l1-rpc-url http://localhost:8545 --private-key 0xbcdf20249abf0ed6d944c0288fad489e33f66b3960d9e6229c1cd214ed3bbe31 --workdir ./ --predeployed-file ./predeployed_allocs.json
	# Generate genesis.json
	./op-deployer inspect genesis 2151908 --workdir ./ > ./genesis-2151908.json
	# Generate rollup.json
	./op-deployer inspect rollup 2151908 --workdir ./ > ./rollup-2151908.json
	sudo rm -rf /tmp/op-data
	mkdir -p /tmp/op-data
	cat > /tmp/op-data/l1-chain-config.json <<'JSON'
	{
		"config": {
			"chainId": 1337,

			"homesteadBlock": 0,
			"eip150Block": 0,
			"eip155Block": 0,
			"eip158Block": 0,
			"byzantiumBlock": 0,
			"constantinopleBlock": 0,
			"petersburgBlock": 0,
			"istanbulBlock": 0,
			"muirGlacierBlock": 0,
			"berlinBlock": 0,
			"londonBlock": 0,

			"terminalTotalDifficulty": 0,
			"depositContractAddress": "0x0000000000000000000000000000000000000000",

			"shanghaiTime": 0,
			"cancunTime": 0,
			"pragueTime": 0,

			"blobSchedule": {
			"cancun": { "target": 3, "max": 6, "baseFeeUpdateFraction": 3338477 },
			"prague": { "target": 6, "max": 9, "baseFeeUpdateFraction": 5007716 }
			}
		}
	}
	JSON
	cp ./genesis-2151908.json /tmp/op-data/genesis.json
	cp ./rollup-2151908.json /tmp/op-data/rollup.json
	mkdir -p /tmp/op-data/op-succinct-proposer/configs/L1
	mkdir -p /tmp/op-data/op-succinct-proposer/configs/L2
	cp /tmp/op-data/l1-chain-config.json /tmp/op-data/op-succinct-proposer/configs/L1/1337.json
# 	cp ./rollup-2151908.json /tmp/op-data/op-succinct-proposer/configs/L2/2151908.json
# 	sha256sum /tmp/op-data/op-succinct-proposer/configs/L2/2151908.json | awk '{print $1}'

.PHONY: deploy-l2-sovereign-smc
deploy-l2-sovereign-smc:
# This is the default prefunded account for the OP Network
	private_key=$$(cast wallet private-key --mnemonic 'test test test test test test test test test test test junk')
	sovereign_admin_addr="0xc653eCD4AC5153a3700Fb13442Bcf00A691cca16"
	sovereign_admin_private_key="0xa574853f4757bfdcbb59b03635324463750b27e16df897f3d00dc6bef2997ae0"
	aggoracle_addr="0x0b68058E5b2592b1f472AdFe106305295A332A7C"
	echo "Building contracts with forge build"
	rm -rf /tmp/contracts
	docker cp l1-fep-network:/contracts /tmp
	pushd /tmp/contracts
	forge build --via-ir --optimizer-runs 10 --evm-version shanghai /tmp/contracts/contracts/sovereignChains/AgglayerBridgeL2.sol
	forge build --via-ir --optimizer-runs 999999 --evm-version shanghai /tmp/contracts/contracts/sovereignChains/AgglayerGERL2.sol
	bridge_impl_nonce=$$(cast nonce --rpc-url "http://localhost:9545" $$sovereign_admin_addr)
	bridge_impl_addr=$$(cast compute-address --nonce "$$bridge_impl_nonce" $$sovereign_admin_addr | sed 's/.*: //')
	ger_impl_addr=$$(cast compute-address --nonce $$((bridge_impl_nonce + 1)) $$sovereign_admin_addr | sed 's/.*: //')
	ger_proxy_addr=$$(cast compute-address --nonce $$((bridge_impl_nonce + 2)) $$sovereign_admin_addr | sed 's/.*: //')
	bridge_proxy_addr=$$(cast compute-address --nonce $$((bridge_impl_nonce + 3)) $$sovereign_admin_addr | sed 's/.*: //')
	cat > /tmp/op-data/l2_deploy_output.json <<JSON
	{
		"bridge_impl_addr": "$$bridge_impl_addr",
		"bridge_proxy_addr": "$$bridge_proxy_addr",
		"ger_impl_addr": "$$ger_impl_addr",
		"ger_proxy_addr": "$$ger_proxy_addr"
	}
	JSON
# This is one way to prefund the bridge. It can also be done with a deposit to some unclaimable network. This step is important and needs to be discussed
	cast send --legacy --value "100ether" --rpc-url "http://localhost:9545" --private-key "$$private_key" "$$bridge_proxy_addr"
	forge create --via-ir --optimizer-runs 10 --legacy --broadcast --rpc-url "http://localhost:9545" --private-key $$sovereign_admin_private_key AgglayerBridgeL2
	forge create --via-ir --optimizer-runs 999999 --legacy --broadcast --rpc-url "http://localhost:9545" --private-key $$sovereign_admin_private_key AgglayerGERL2 --constructor-args "$$bridge_proxy_addr"
	calldata=$$(cast calldata 'initialize(address _globalExitRootUpdater, address _globalExitRootRemover)' $$aggoracle_addr $$sovereign_admin_addr)
	forge create --via-ir --legacy --broadcast --rpc-url "http://localhost:9545" --private-key $$sovereign_admin_private_key TransparentUpgradeableProxy --constructor-args "$$ger_impl_addr" $$sovereign_admin_addr "$$calldata"
	initNetworkID="2151908"
	initGasTokenAddress="0x0000000000000000000000000000000000000000"
	initGasTokenNetwork="0"
	initGlobalExitRootManager=$$ger_proxy_addr
	initPolygonRollupManager=$$(docker exec -ti l1-fep-network cat /config/deploy_output.json | jq -r .polygonRollupManagerAddress)
	initGasTokenMetadata=0x
	initBridgeManager=$$sovereign_admin_addr
	initSovereignWETHAddress="0x0000000000000000000000000000000000000000"
	initSovereignWETHAddressIsNotMintable="false"
	initEmergencyBridgePauser="0xc653eCD4AC5153a3700Fb13442Bcf00A691cca16"
	initEmergencyBridgeUnpauser="0xc653eCD4AC5153a3700Fb13442Bcf00A691cca16"
	initProxiedTokensManager="0xc653eCD4AC5153a3700Fb13442Bcf00A691cca16"
	calldata=$$(cast calldata 'function initialize(uint32 _networkID, address _gasTokenAddress, uint32 _gasTokenNetwork, address _globalExitRootManager, address _polygonRollupManager, bytes _gasTokenMetadata, address _bridgeManager, address _sovereignWETHAddress, bool _sovereignWETHAddressIsNotMintable, address _emergencyBridgePauser, address _emergencyBridgeUnpauser, address _proxiedTokensManager)' $$initNetworkID "$$initGasTokenAddress" $$initGasTokenNetwork "$$initGlobalExitRootManager" "$$initPolygonRollupManager" $$initGasTokenMetadata $$initBridgeManager "$$initSovereignWETHAddress" $$initSovereignWETHAddressIsNotMintable "$$initEmergencyBridgePauser" "$$initEmergencyBridgeUnpauser" "$$initProxiedTokensManager")
	forge create --via-ir --legacy --broadcast --rpc-url "http://localhost:9545" --private-key $$sovereign_admin_private_key TransparentUpgradeableProxy --constructor-args "$$bridge_impl_addr" $$sovereign_admin_addr "$$calldata"
	popd

